import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

import 'audio_service.dart';

/// The platform [AudioBackend] on `audioplayers` (through `flame_audio`,
/// §8.1). SFX voices use the low-latency mode (Android `SoundPool`; one
/// loaded copy per file, shared by its voices); music uses the media
/// player, looping.
///
/// The audio session (D062): iOS `ambient` (honors the silent switch and
/// mixes with the player's own music), Android `USAGE_GAME` without
/// requesting audio focus (follows the media volume; Android has no
/// silent switch for media).
class AudioplayersBackend implements AudioBackend {
  static const String sfxFolder = 'audio/sfx/';
  static const String musicFolder = 'audio/music/';

  static final AudioContext context = AudioContext(
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.game,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  @override
  Future<void> init() async {
    if (kIsWeb) return; // the web has no audio session to set
    await AudioPlayer.global.setAudioContext(context);
  }

  @override
  SfxVoice sfxVoice(String file) => _Sfx('$sfxFolder$file');

  @override
  MusicVoice musicVoice(String file) => _Music('$musicFolder$file');
}

final class _Sfx implements SfxVoice {
  _Sfx(this.asset);

  final String asset;
  final AudioPlayer _player = AudioPlayer();
  bool _ready = false;

  @override
  Future<void> load() async {
    await _player.setPlayerMode(PlayerMode.lowLatency);
    await _player.setReleaseMode(ReleaseMode.stop);
    await _player.setSourceAsset(asset);
    _ready = true;
  }

  @override
  void play(double volume) {
    if (!_ready) return;
    // Low-latency players only restart from a stop (no completion event).
    _player
        .stop()
        .then((_) => _player.setVolume(volume))
        .then((_) => _player.resume())
        .catchError((Object e) => debugPrint('sfx $asset: $e'));
  }

  @override
  void stop() {
    if (_ready) _player.stop().catchError((Object _) {});
  }

  @override
  Future<void> dispose() => _player.dispose();
}

final class _Music implements MusicVoice {
  _Music(this.asset);

  final String asset;
  final AudioPlayer _player = AudioPlayer();

  @override
  Future<void> load() async {
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.setVolume(0);
    await _player.setSourceAsset(asset);
  }

  @override
  Future<bool> play() async {
    try {
      await _player.resume();
      return true;
    } on Object catch (e) {
      // Web: autoplay is refused until the first user gesture.
      debugPrint('music $asset: $e');
      return false;
    }
  }

  @override
  void pause() => _player.pause().catchError((Object _) {});

  @override
  void setVolume(double volume) =>
      _player.setVolume(volume).catchError((Object _) {});

  @override
  Future<Duration?> position() async {
    try {
      return await _player.getCurrentPosition();
    } on Object {
      return null;
    }
  }

  @override
  Future<void> seek(Duration position) async {
    try {
      await _player.seek(position);
    } on Object catch (e) {
      debugPrint('music seek $asset: $e');
    }
  }

  @override
  Future<void> dispose() => _player.dispose();
}
