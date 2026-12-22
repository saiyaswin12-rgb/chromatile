import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../theme/motion.dart';
import 'audio_backend.dart';
import 'sfx.dart';

export 'audio_backend.dart' show AudioBackend, SilentAudioBackend;
export 'sfx.dart';

/// The game's sound (BUILD_PLAN §5, P5.2): one-shots with random
/// variations and voice limits, the ambient loops with crossfades, the
/// danger-state low-pass, separate SFX and music volumes, ducking and the
/// device's silent mode.
///
/// The low-pass is a crossfade to a pre-rendered low-passed twin of the
/// loop, because the players have no filter (D062).
class AudioService {
  AudioService(this._backend, {math.Random? random})
    : _random = random ?? math.Random(),
      _fades = true;

  /// Plays nothing (tests, scenes, benchmarks).
  AudioService.silent()
    : _backend = const SilentAudioBackend(),
      _random = math.Random(),
      _fades = false;

  final AudioBackend _backend;
  final math.Random _random;

  /// False when nothing can be heard: no fade timer runs then.
  final bool _fades;

  /// The music's level in the mix at full volume: a bed under the SFX.
  static const double musicMix = 0.42;

  /// The music's level while a big sound plays (`Sfx.ducks`).
  static const double momentDuck = 0.55;

  /// The music fades in steps of this length.
  static const Duration fadeStep = Duration(milliseconds: 40);

  double _sfxVolume = 1;
  double _musicVolume = 1;
  final ValueNotifier<bool> _silent = ValueNotifier(false);
  bool _ducked = false;
  bool _background = false;
  bool _danger = false;
  MusicTrack? _track;
  Timer? _fader;
  int _momentSteps = 0;
  final Map<String, _Lane> _lanes = {};
  int _lastPlace = -1;

  /// The music that should be playing.
  MusicTrack? get track => _track;
  bool get danger => _danger;

  /// The device is on silent or vibrate: nothing sounds.
  ValueListenable<bool> get deviceSilent => _silent;

  /// Preloads the one-shots and follows the device's silent mode.
  Future<void> init() async {
    _backend.listenDeviceSilent(_setDeviceSilent);
    _setDeviceSilent(await _backend.isDeviceSilent());
    await _backend.loadSfx({
      for (final s in Sfx.values)
        for (var i = 0; i < s.files.length; i++) s.asset(i): s.voices,
    });
    // The danger twin must come in on time, not after a load.
    try {
      await _backend.prepareLoop(MusicTrack.game.lowAsset!);
    } on Object catch (e) {
      debugPrint('Audio: danger loop not loaded: $e');
    }
  }

  // ── Volumes ─────────────────────────────────────────────────────────────

  /// Settings → Sound (0–1).
  double get sfxVolume => _sfxVolume;
  set sfxVolume(double v) => _sfxVolume = v.clamp(0.0, 1.0);

  /// Settings → Music (0–1).
  double get musicVolume => _musicVolume;
  set musicVolume(double v) {
    final next = v.clamp(0.0, 1.0);
    if (next == _musicVolume) return;
    _musicVolume = next;
    _applyLanes();
  }

  // ── One-shots ───────────────────────────────────────────────────────────

  /// Plays [sfx]; [variant] picks a file (the chime's note, the burst's
  /// wave), [gain] scales its level. `place` picks a random variation,
  /// never the same twice in a row.
  void play(Sfx sfx, {int? variant, double gain = 1}) {
    var v = variant ?? 0;
    if (variant == null && sfx == Sfx.place) {
      v = _random.nextInt(sfx.files.length - (_lastPlace < 0 ? 0 : 1));
      if (_lastPlace >= 0 && v >= _lastPlace) v++;
      _lastPlace = v;
    }
    final volume = sfx.volume * gain * _sfxVolume;
    if (volume <= 0 || _silent.value || _ducked || _background) return;
    _backend.playSfx(sfx.asset(v), volume);
    if (sfx.ducks) {
      _momentSteps = _stepsIn(Motion.musicMomentDuck);
      _startFader();
    }
  }

  // ── Music ───────────────────────────────────────────────────────────────

  /// Crossfades to [track] (null: fades out).
  void playMusic(MusicTrack? track) {
    if (track == _track) return;
    _track = track;
    _danger = false;
    _retarget(Motion.musicCrossfade);
  }

  /// The danger state (§4.5): the music filters down, and back.
  void setDanger(bool danger) {
    if (danger == _danger) return;
    _danger = danger;
    _retarget(danger ? Motion.dangerFilterIn : Motion.dangerFilterOut);
  }

  /// Which loops should sound, and how fast to get there.
  void _retarget(Duration fade) {
    final track = _track;
    final low = track?.lowAsset;
    final filtered = _danger && low != null;
    for (final MapEntry(key: asset, value: lane) in _lanes.entries) {
      lane
        ..target = 0
        // The open loop keeps running silently under its filtered twin, so
        // the way back is seamless.
        ..keep = filtered && asset == track?.asset
        ..step = _stepFor(fade);
    }
    if (track != null) {
      final open = _lane(track.asset)..step = _stepFor(fade);
      if (filtered) {
        open.keep = true;
        _lane(low, alignTo: track.asset)
          ..target = 1
          ..step = _stepFor(fade);
      } else {
        open.target = 1;
      }
    }
    _startFader();
  }

  _Lane _lane(String asset, {String? alignTo}) {
    final running = _lanes[asset];
    if (running != null) return running;
    _start(asset, alignTo: alignTo);
    return _lanes[asset] = _Lane();
  }

  void _start(String asset, {String? alignTo}) {
    unawaited(
      _backend
          .startLoop(asset, 0, alignTo: alignTo)
          .then<void>(
            (_) => _applyLanes(),
            onError: (Object e) => debugPrint('Audio: $asset: $e'),
          ),
    );
  }

  static int _stepsIn(Duration d) =>
      math.max(1, d.inMicroseconds ~/ fadeStep.inMicroseconds);
  static double _stepFor(Duration fade) => 1 / _stepsIn(fade);

  // The fader only runs while something fades.
  void _startFader() {
    if (_fades) _fader ??= Timer.periodic(fadeStep, (_) => _fade());
  }

  double _moment = 1;

  void _fade() {
    var busy = false;
    if (_momentSteps > 0) {
      _momentSteps--;
      _moment = math.max(momentDuck, _moment - 0.15);
      busy = true;
    } else if (_moment < 1) {
      _moment = math.min(1, _moment + 0.03);
      busy = _moment < 1;
    }
    for (final MapEntry(key: asset, value: lane) in _lanes.entries.toList()) {
      final d = lane.target - lane.level;
      if (d.abs() <= lane.step) {
        lane.level = lane.target;
        if (lane.level == 0 && !lane.keep) {
          _lanes.remove(asset);
          _backend.stopLoop(asset);
        }
      } else {
        lane.level += lane.step * d.sign;
        busy = true;
      }
    }
    _applyLanes();
    if (!busy) {
      _fader?.cancel();
      _fader = null;
    }
  }

  void _applyLanes() {
    final muted = _silent.value || _ducked;
    final base = muted ? 0.0 : musicMix * _musicVolume * _moment;
    for (final MapEntry(key: asset, value: lane) in _lanes.entries) {
      // Equal power, so a crossfade doesn't dip in the middle.
      final v = base * math.sin(lane.level * math.pi / 2);
      if (v == lane.applied) continue;
      lane.applied = v;
      _backend.setLoopVolume(asset, v);
    }
  }

  // ── Interruptions ───────────────────────────────────────────────────────

  /// Silences everything while an ad plays (S46), and brings it back.
  void duck() {
    _ducked = true;
    _applyLanes();
  }

  void unduck() {
    _ducked = false;
    _applyLanes();
  }

  /// The app went to the background: the music stops where it is.
  void pause() {
    if (_background) return;
    _background = true;
    _backend.pauseLoops();
  }

  /// The app is back.
  void resume() {
    if (!_background) return;
    _background = false;
    _backend.resumeLoops();
    unawaited(_backend.isDeviceSilent().then(_setDeviceSilent));
  }

  /// A touch: browsers only allow sound from here on.
  void unlock() => _backend.unlock();

  void _setDeviceSilent(bool silent) {
    if (silent == _silent.value) return;
    _silent.value = silent;
    _applyLanes();
  }

  Future<void> dispose() async {
    _fader?.cancel();
    _fader = null;
    _lanes.clear();
    await _backend.dispose();
  }
}

/// One loop's fade: [level] moves to [target] by [step] per tick.
class _Lane {
  double level = 0;
  double target = 0;
  double step = 1;
  double? applied;

  /// Keep the loop running at level 0.
  bool keep = false;
}
