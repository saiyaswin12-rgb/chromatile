import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../debug/scene_harness.dart';
import '../../game/vfx/sky/sky_renderer.dart';
import '../../game/vfx/sky/sky_tilt.dart';
import '../../theme/tokens.dart';

/// The Living Sky behind Flutter screens (BUILD_PLAN §3.7). It shares the
/// one [SkyRenderer] with the Flame `SkyComponent`.
///
/// Time comes from `SceneClock`, so scenes freeze it; tilt parallax is off
/// while frozen, so captures are deterministic.
class SkyBackground extends StatefulWidget {
  const SkyBackground({
    super.key,
    this.params = const SkyParams(),
    this.tilt = true,
    this.child,
  });

  /// Tint, warmth and reduce-motion (the parallax field is filled in here).
  final SkyParams params;

  /// Use the accelerometer parallax when a sensor exists.
  final bool tilt;

  final Widget? child;

  @override
  State<SkyBackground> createState() => _SkyBackgroundState();
}

class _SkyBackgroundState extends State<SkyBackground>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_onTick);
  Duration _elapsed = Duration.zero;
  Duration _last = Duration.zero;
  Offset _parallax = Offset.zero;
  SkyRenderer? _renderer = SkyRenderer.instance;

  bool get _useTilt => widget.tilt && !SceneClock.isFrozen;

  @override
  void initState() {
    super.initState();
    if (_renderer == null) {
      SkyRenderer.load().then((r) {
        if (mounted) setState(() => _renderer = r);
      });
    }
    if (_useTilt) SkyTilt.instance.retain();
    if (!SceneClock.isFrozen) _ticker.start();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    setState(() {
      _elapsed = elapsed;
      if (_useTilt) {
        _parallax = SkyTilt.ease(_parallax, SkyTilt.instance.target, dt);
      }
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    if (_useTilt) SkyTilt.instance.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final renderer = _renderer;
    return CustomPaint(
      painter: renderer == null
          ? null
          : _SkyPainter(
              renderer,
              SceneClock.now(_elapsed),
              widget.params.copyWith(parallax: _parallax),
            ),
      child: renderer == null
          ? ColoredBox(color: Tokens.bgDeep, child: widget.child)
          : widget.child,
    );
  }
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.renderer, this.time, this.params);

  final SkyRenderer renderer;
  final Duration time;
  final SkyParams params;

  @override
  void paint(Canvas canvas, Size size) =>
      renderer.paint(canvas, size, time: time, params: params);

  @override
  bool shouldRepaint(_SkyPainter old) =>
      old.time != time || old.params != params || old.renderer != renderer;
}
