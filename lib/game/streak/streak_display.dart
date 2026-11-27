import 'dart:ui' show lerpDouble;

import 'package:flutter/animation.dart' show Curves;

import '../../theme/motion.dart';

/// What the streak shows at one moment (BUILD_PLAN §4.4, §3.7).
final class StreakLook {
  const StreakLook({
    this.rim = 0,
    this.fire = 0,
    this.heat = 1,
    this.warmth = 0,
  });

  /// 0–1: the rim light's gold, mapped to `Motion.rimStreakFrom` →
  /// `Motion.rimStreakTo` by the board renderer.
  final double rim;

  /// 0–1: the ember-fire flow's strength (0 below `Motion.rimFireStreak`).
  final double fire;

  /// 1 = hot; falls toward 0 as a broken streak's rim cools (the flames
  /// redden before they die).
  final double heat;

  /// 0–1: the sky's gold warmth (`SkyParams.warmth`).
  final double warmth;

  static StreakLook lerp(StreakLook a, StreakLook b, double t) => StreakLook(
    rim: lerpDouble(a.rim, b.rim, t)!,
    fire: lerpDouble(a.fire, b.fire, t)!,
    heat: lerpDouble(a.heat, b.heat, t)!,
    warmth: lerpDouble(a.warmth, b.warmth, t)!,
  );

  @override
  String toString() =>
      'StreakLook(rim $rim, fire $fire, heat $heat, warmth $warmth)';
}

/// The streak visuals' state across moves (S22, D053): the rim light, the
/// ember fire, the sky warmth and the combo badge. Moves change it through
/// [change] when their `StreakCue` fires on the game clock (so a hitstop
/// holds it); [update] advances it by game time.
///
/// Escalation (not spec values; §4.4 only fixes the ends): the rim's gold
/// rises by a fifth per streak level and is full at [rimFullStreak]; the
/// fire starts at `Motion.rimFireStreak` at [fireStart] and grows by
/// [fireStep] per level; the sky warms by a quarter per level from 2.
final class StreakDisplay {
  StreakDisplay([int streak = 0]) {
    jump(streak);
  }

  /// The streak at which the rim light reaches 100% gold.
  static const int rimFullStreak = 5;

  /// Fire strength at `Motion.rimFireStreak`, and its growth per level.
  static const double fireStart = 0.55;
  static const double fireStep = 0.15;

  /// A rising streak eases its rim, fire and sky in over this long.
  static const Duration rise = Duration(milliseconds: 260);

  /// The badge's break: cracks spread, then the pieces fall
  /// (`Motion.rimCool` long in all, like the rim's cooling).
  static const Duration crackSpread = Duration(milliseconds: 90);

  /// The look a steady [streak] shows.
  static StreakLook lookFor(int streak) => StreakLook(
    rim: (streak / rimFullStreak).clamp(0.0, 1.0),
    fire: streak < Motion.rimFireStreak
        ? 0
        : (fireStart + fireStep * (streak - Motion.rimFireStreak)).clamp(
            0.0,
            1.0,
          ),
    warmth: ((streak - 1) / (rimFullStreak - 1)).clamp(0.0, 1.0),
  );

  int _streak = 0;
  StreakLook _from = const StreakLook();
  StreakLook _to = const StreakLook();
  Duration _age = Duration.zero;
  Duration _length = Duration.zero;
  bool _cooling = false;

  // The badge: when it last punched, and the badge breaking apart.
  Duration _badgeAge = Duration.zero;
  int? _brokenStreak;
  Duration _breakAge = Duration.zero;
  int _breaks = 0;

  /// The streak shown now.
  int get streak => _streak;

  /// Shows [streak] at once, without animation (a new run, a scene).
  void jump(int streak) {
    _streak = streak;
    _from = _to = lookFor(streak);
    _age = _length = Duration.zero;
    _cooling = false;
    _badgeAge = Motion.comboPunch;
    _brokenStreak = null;
  }

  /// A move changed the streak to [streak] (its cue fired now).
  void change(int streak) {
    if (streak == _streak) return;
    final before = _streak;
    _from = look;
    _to = lookFor(streak);
    _age = Duration.zero;
    _cooling = streak < before;
    _length = _cooling ? Motion.rimCool : rise;
    _streak = streak;
    if (streak >= Motion.comboMinStreak) {
      _badgeAge = Duration.zero;
      _brokenStreak = null;
    } else if (before >= Motion.comboMinStreak) {
      // §4.4: the badge cracks and falls apart.
      _brokenStreak = before;
      _breakAge = Duration.zero;
      _breaks++;
    }
  }

  /// Advances by [dt] seconds of game time.
  void update(double dt) {
    final d = Duration(microseconds: (dt * 1e6).round());
    _age += d;
    _badgeAge += d;
    if (_brokenStreak != null) {
      _breakAge += d;
      if (_breakAge >= Motion.rimCool) _brokenStreak = null;
    }
  }

  /// The rim, fire and sky now.
  StreakLook get look {
    if (_length == Duration.zero || _age >= _length) return _to;
    final u = _age.inMicroseconds / _length.inMicroseconds;
    if (!_cooling) {
      return StreakLook.lerp(_from, _to, Curves.easeOutCubic.transform(u));
    }
    // §4.4 streak break: the rim cools over `Motion.rimCool`. The gold and
    // the sky ease out; the flames redden as they shrink and go out.
    final ease = Curves.easeOut.transform(u);
    return StreakLook(
      rim: lerpDouble(_from.rim, _to.rim, ease)!,
      warmth: lerpDouble(_from.warmth, _to.warmth, ease)!,
      fire: lerpDouble(_from.fire, _to.fire, Curves.easeOutQuad.transform(u))!,
      heat: 1 - ease,
    );
  }

  /// The combo badge now, or null when none shows.
  ComboBadgeView? get badge {
    final broken = _brokenStreak;
    if (broken != null) {
      return ComboBadgeView(
        streak: broken,
        scale: 1,
        breakT: _breakAge.inMicroseconds / 1e6,
        breakSeed: _breaks,
      );
    }
    if (_streak < Motion.comboMinStreak) return null;
    final u = (_badgeAge.inMicroseconds / Motion.comboPunch.inMicroseconds)
        .clamp(0.0, 1.0);
    // §4.4: a scale punch from 1.3 to 1.0 over 180 ms.
    final scale = lerpDouble(
      Motion.comboPunchFrom,
      Motion.comboPunchTo,
      Curves.easeOutCubic.transform(u),
    )!;
    return ComboBadgeView(streak: _streak, scale: scale, punch: 1 - u);
  }
}

/// The combo badge at one moment.
final class ComboBadgeView {
  const ComboBadgeView({
    required this.streak,
    required this.scale,
    this.punch = 0,
    this.breakT,
    this.breakSeed = 0,
  });

  /// The number shown ("COMBO ×[streak]").
  final int streak;

  /// The punch scale (1.3 → 1.0).
  final double scale;

  /// 1 at the punch's start, 0 once settled (the flash of a new level).
  final double punch;

  /// Seconds since the badge started breaking, or null while whole.
  final double? breakT;

  /// Varies the crack pattern from one break to the next.
  final int breakSeed;

  bool get breaking => breakT != null;
}
