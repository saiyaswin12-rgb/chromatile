import 'dart:math' as math;

import '../../theme/motion.dart';

/// Hitstop (freeze-frame, BUILD_PLAN §4.3): while it runs, game time stands
/// still (the effect timelines, the score count-up, the shake, the
/// game-over sequence) while the UI, the drag, the sky and the particles
/// keep moving on real time.
///
/// Freezes **nest**: a hitstop triggered during another one adds its
/// length to the freeze still to come, and one continuous freeze is
/// **capped** at [cap] (`Motion.hitstopCap`), so a long chain never stalls
/// the game. Times are whole microseconds, so splitting a frame into
/// frozen and running parts is exact (scenes are deterministic).
final class Hitstop {
  Hitstop({this.cap = Motion.hitstopCap});

  /// The longest one continuous freeze may last.
  final Duration cap;

  int _remaining = 0; // µs of freeze still to come
  int _elapsed = 0; // µs the current freeze has already lasted
  int _depth = 0;

  /// True while game time is frozen.
  bool get active => _remaining > 0;

  /// The game-time scale: 0 while frozen, else 1.
  double get scale => active ? 0 : 1;

  /// Freeze still to come.
  Duration get remaining => Duration(microseconds: _remaining);

  /// How many hitstops the current freeze is made of (0 when running).
  int get depth => active ? _depth : 0;

  /// Freezes game time for [length] more (nested on a running freeze),
  /// up to [cap] for the whole continuous freeze.
  void trigger(Duration length) {
    if (length <= Duration.zero) return;
    if (!active) {
      _elapsed = 0;
      _depth = 0;
    }
    final total = math.min(
      _elapsed + _remaining + length.inMicroseconds,
      cap.inMicroseconds,
    );
    _remaining = math.max(0, total - _elapsed);
    if (_remaining > 0) _depth++;
  }

  /// Spends [us] microseconds of real time: the freeze takes what it
  /// still needs and the rest (the game time that passes) is returned.
  int consume(int us) {
    if (_remaining <= 0 || us <= 0) return us;
    if (us < _remaining) {
      _remaining -= us;
      _elapsed += us;
      return 0;
    }
    final left = us - _remaining;
    _remaining = 0;
    _elapsed = 0;
    _depth = 0;
    return left;
  }

  /// Ends any freeze (restart).
  void reset() {
    _remaining = 0;
    _elapsed = 0;
    _depth = 0;
  }
}
