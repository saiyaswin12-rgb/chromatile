import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../theme/motion.dart';
import 'event_timeline.dart';

/// Screen shake (§4.2): [ShakeCue.amplitude] px, decaying to 0 over
/// `Motion.shakeDecay` (quadratic), on a deterministic wobble.
abstract final class ScreenShake {
  static Offset offset(ShakeCue cue, double u) {
    final d = Motion.shakeDecay.inMicroseconds / 1e6;
    if (u < 0 || u >= d) return Offset.zero;
    final k = math.pow(1 - u / d, 2) * cue.amplitude;
    return Offset(
      math.sin(u * 2 * math.pi * 31) * k,
      math.cos(u * 2 * math.pi * 23 + 0.7) * k,
    );
  }
}
