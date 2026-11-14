import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../theme/tokens.dart';

/// Optional device-tilt parallax for the sky motes (BUILD_PLAN §3.7):
/// gravity on the x/y axes maps to at most ±`Tokens.moteTilt` dp.
///
/// [target] is where the tilt points now; callers ease toward it each frame
/// with [ease], so the offset glides in when readings start and glides back
/// to zero when they stop. Without a sensor (web, desktop, errors) it
/// simply stays at zero.
final class SkyTilt {
  SkyTilt._();

  static final SkyTilt instance = SkyTilt._();

  StreamSubscription<AccelerometerEvent>? _sub;
  int _users = 0;
  Offset _target = Offset.zero;
  Timer? _stale;

  /// Where the tilt points now, in dp.
  Offset get target => _target;

  /// Starts listening (reference-counted with [release]).
  void retain() {
    if (_users++ > 0) return;
    // The plugin also fails asynchronously outside the stream (e.g. its
    // un-awaited sampling-period call when there is no sensor plugin); the
    // guarded zone catches those too.
    runZonedGuarded(() {
      _sub = accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval)
          .listen(_onEvent, onError: (_) => _stop(), cancelOnError: true);
    }, (_, _) => _stop());
  }

  /// Stops listening once every user has released.
  void release() {
    if (_users == 0 || --_users > 0) return;
    _stop();
  }

  void _onEvent(AccelerometerEvent e) {
    const g = 9.81;
    final x = (-e.x / g).clamp(-1.0, 1.0);
    final y = (e.y / g - 0.6).clamp(-1.0, 1.0); // phone held ~37° upright
    _target = Offset(x, y) * Tokens.moteTilt;
    // No readings for a second: drift back to centre.
    _stale?.cancel();
    _stale = Timer(const Duration(seconds: 1), () => _target = Offset.zero);
  }

  void _stop() {
    _sub?.cancel();
    _sub = null;
    _stale?.cancel();
    _target = Offset.zero;
  }

  /// Moves [current] toward [target] over about a quarter second.
  static Offset ease(Offset current, Offset target, double dtSeconds) {
    final k = (dtSeconds * 4).clamp(0.0, 1.0);
    return current + (target - current) * k;
  }
}
