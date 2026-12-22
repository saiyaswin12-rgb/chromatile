import 'dart:async';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'audio_backend.dart';

AudioBackend createPlatformBackend() => PlayerAudioBackend();

/// [AudioBackend] on `flame_audio` players: one-shots in low-latency mode
/// (Android `SoundPool`), loops as media players.
class PlayerAudioBackend implements AudioBackend {
  final Map<String, _Voices> _sfx = {};
  final Map<String, _Loop> _loops = {};

  static const MethodChannel _device = MethodChannel('chromatile/device_audio');

  // No audio focus: the game mixes with the player's own music instead of
  // stopping it. iOS `ambient` also follows the silent switch.
  static final AudioContext _context = AudioContext(
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
  );

  // Assets are addressed by their full path.
  final AudioCache _cache = AudioCache(prefix: '');

  Future<AudioPlayer> _create(
    String asset,
    PlayerMode mode,
    ReleaseMode release,
  ) async {
    final player = AudioPlayer()
      ..audioCache = _cache
      // Nobody reads positions: the default updater would ask the platform
      // for one on every frame.
      ..positionUpdater = null;
    await player.setPlayerMode(mode);
    await player.setAudioContext(_context);
    await player.setReleaseMode(release);
    await player.setSource(AssetSource(asset));
    return player;
  }

  @override
  Future<void> loadSfx(Map<String, int> voices) async {
    for (final MapEntry(key: asset, value: count) in voices.entries) {
      try {
        _sfx[asset] = _Voices([
          for (var i = 0; i < count; i++)
            await _create(asset, PlayerMode.lowLatency, ReleaseMode.stop),
        ]);
      } on Object catch (e) {
        debugPrint('Audio: $asset not loaded: $e');
      }
    }
  }

  @override
  void playSfx(String asset, double volume) => _sfx[asset]?.play(volume);

  Future<AudioPlayer> _loopPlayer(String asset, _Loop loop) =>
      loop.loading ??= _create(
        asset,
        PlayerMode.mediaPlayer,
        ReleaseMode.loop,
      ).then((p) => loop.player = p);

  @override
  Future<void> prepareLoop(String asset) =>
      _loopPlayer(asset, _loops.putIfAbsent(asset, _Loop.new));

  /// Nothing to unlock outside a browser.
  @override
  void unlock() {}

  @override
  Future<void> startLoop(String asset, double volume, {String? alignTo}) async {
    final loop = _loops.putIfAbsent(asset, _Loop.new);
    final run = ++loop.run;
    loop.volume = volume;
    final player = await _loopPlayer(asset, loop);
    if (loop.run != run) return; // stopped or restarted while loading
    await player.setVolume(loop.volume);
    final at = await _loops[alignTo]?.player?.getCurrentPosition();
    if (at != null) await player.seek(at);
    if (loop.run != run) return;
    loop.playing = true;
    if (!_paused) await player.resume();
  }

  @override
  void setLoopVolume(String asset, double volume) {
    final loop = _loops[asset];
    if (loop == null) return;
    loop.volume = volume;
    _quietly(loop.player?.setVolume(volume));
  }

  @override
  void stopLoop(String asset) {
    final loop = _loops[asset];
    if (loop == null) return;
    loop
      ..run += 1
      ..playing = false;
    _quietly(loop.player?.stop());
  }

  bool _paused = false;

  @override
  void pauseLoops() {
    _paused = true;
    for (final l in _loops.values.where((l) => l.playing)) {
      _quietly(l.player?.pause());
    }
  }

  @override
  void resumeLoops() {
    _paused = false;
    for (final l in _loops.values.where((l) => l.playing)) {
      _quietly(l.player?.resume());
    }
  }

  @override
  Future<bool> isDeviceSilent() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _device.invokeMethod<bool>('isSilent') ?? false;
    } on Object catch (e) {
      debugPrint('Audio: silent mode unknown: $e');
      return false;
    }
  }

  @override
  void listenDeviceSilent(void Function(bool silent) onChange) {
    _device.setMethodCallHandler((call) async {
      if (call.method == 'silentChanged') onChange(call.arguments as bool);
    });
  }

  @override
  Future<void> dispose() async {
    _device.setMethodCallHandler(null);
    await Future.wait([
      for (final v in _sfx.values)
        for (final p in v.players) p.dispose(),
      for (final l in _loops.values) ?l.player?.dispose(),
    ]);
    _sfx.clear();
    _loops.clear();
  }
}

void _quietly(Future<void>? f) {
  if (f == null) return;
  unawaited(
    f.catchError((Object e) {
      debugPrint('Audio: $e');
    }),
  );
}

/// The preloaded copies of one sound, used in turn: the next one to play is
/// always the oldest.
class _Voices {
  _Voices(this.players);

  final List<AudioPlayer> players;
  int _next = 0;

  void play(double volume) {
    final player = players[_next];
    _next = (_next + 1) % players.length;
    _quietly(_restart(player, volume));
  }

  // Low-latency players never report their end, so each is rewound right
  // before it plays again.
  static Future<void> _restart(AudioPlayer player, double volume) async {
    if (player.state != PlayerState.stopped) await player.stop();
    if (player.volume != volume) await player.setVolume(volume);
    await player.resume();
  }
}

class _Loop {
  Future<AudioPlayer>? loading;
  AudioPlayer? player;
  double volume = 0;
  bool playing = false;

  /// Counts starts and stops, so a slow start notices it is outdated.
  int run = 0;
}
