import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../theme/motion.dart';

/// The HUD score's count-up (BUILD_PLAN §4.5), on the game clock so frozen
/// scenes show it exactly: a new target counts up from the value shown over
/// `Motion.countUpFor(delta)` with `Motion.countUpCurve`, and every digit
/// that changes ticks with a tiny vertical scale. The HUD listens to it.
final class ScoreTicker extends ChangeNotifier {
  ScoreTicker(int value) : _shown = value, _to = value, _from = value;

  /// A digit's tick: its vertical scale peaks at 1 + [tickAmount] and comes
  /// back over [tickLength] (§4.5 says "a tiny vertical scale"; these are
  /// not spec values, D047).
  static const double tickAmount = 0.12;
  static const Duration tickLength = Duration(milliseconds: 90);

  int _shown;
  int _to;
  int _from;
  Duration _elapsed = Duration.zero;
  Duration _duration = Duration.zero;
  Duration _clock = Duration.zero;

  // When each digit (by position from the right) last changed.
  final List<Duration> _ticks = [];

  /// The value the HUD shows now.
  int get value => _shown;

  /// The value it is counting toward.
  int get target => _to;

  bool get counting => _shown != _to;

  /// Starts counting from the value shown to [target], after [delay].
  void countTo(int target, {Duration delay = Duration.zero}) {
    if (target == _to) return;
    _from = _shown;
    _to = target;
    _elapsed = -delay;
    _duration = Motion.countUpFor((target - _shown).abs());
  }

  /// Shows [value] at once (a new run).
  void jump(int value) {
    _shown = _to = _from = value;
    _ticks.clear();
    notifyListeners();
  }

  /// Advances the count by [dt] seconds. No time passing changes nothing
  /// and notifies no one: Flame calls `update(0)` from inside the
  /// GameWidget's build, where a notification would rebuild the HUD during
  /// a build (S20 fix).
  void update(double dt) {
    if (dt <= 0) return;
    final step = Duration(microseconds: (dt * 1e6).round());
    _clock += step;
    var changed = false;
    if (_shown != _to) {
      _elapsed += step;
      final u = _elapsed <= Duration.zero || _duration == Duration.zero
          ? (_elapsed > Duration.zero ? 1.0 : 0.0)
          : math.min(1.0, _elapsed.inMicroseconds / _duration.inMicroseconds);
      final next = u >= 1
          ? _to
          : (_from + (_to - _from) * Motion.countUpCurve.transform(u)).round();
      if (next != _shown) {
        _markTicks(_shown, next);
        _shown = next;
        changed = true;
      }
    }
    if (changed || _ticking) notifyListeners();
  }

  bool get _ticking => _ticks.any((t) => _clock - t < tickLength);

  void _markTicks(int from, int to) {
    final a = from.toString();
    final b = to.toString();
    for (var i = 0; i < b.length; i++) {
      final da = i < a.length ? a[a.length - 1 - i] : '';
      final db = b[b.length - 1 - i];
      while (_ticks.length <= i) {
        _ticks.add(-tickLength);
      }
      if (da != db) _ticks[i] = _clock;
    }
  }

  /// The vertical scale of the digit [fromRight] places from the right.
  double digitScaleY(int fromRight) {
    if (fromRight >= _ticks.length) return 1;
    final u =
        (_clock - _ticks[fromRight]).inMicroseconds / tickLength.inMicroseconds;
    if (u < 0 || u >= 1) return 1;
    return 1 + tickAmount * math.sin(math.pi * u);
  }
}
