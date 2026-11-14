import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../theme/tokens.dart';

/// A small faceted crystal (an octagon of 8 facets lit from the top-left),
/// the knob of [GlassToggle] and [GlassSlider] (BUILD_PLAN §6.1 "gem-shaped
/// knobs"), echoing the board's Gems.
class GemKnobPainter extends CustomPainter {
  const GemKnobPainter(this.swatch, {this.glow = 0.5});

  final ChromaSwatch swatch;

  /// 0–1 halo strength (brighter when on or dragged).
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      r * 1.5,
      Paint()
        ..shader = RadialGradient(
          colors: [
            swatch.glow.withValues(alpha: 0.30 + 0.35 * glow),
            swatch.glow.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r * 1.5)),
    );
    final v = [
      for (var i = 0; i < 8; i++)
        c +
            Offset(
                  math.cos(math.pi / 8 + i * math.pi / 4),
                  math.sin(math.pi / 8 + i * math.pi / 4),
                ) *
                r,
    ];
    const lamp = Offset(-math.sqrt1_2, -math.sqrt1_2);
    for (var i = 0; i < 8; i++) {
      final mid = (v[i] + v[(i + 1) % 8]) / 2 - c;
      final facing = (mid.dx * lamp.dx + mid.dy * lamp.dy) / mid.distance;
      final shade = facing > 0.35
          ? swatch.light
          : facing < -0.35
          ? swatch.dark
          : swatch.base;
      canvas.drawPath(
        Path()..addPolygon([c, v[i], v[(i + 1) % 8]], true),
        Paint()
          ..color = Color.lerp(
            shade,
            i.isEven ? swatch.light : swatch.dark,
            0.15,
          )!,
      );
    }
    canvas.drawPath(
      Path()..addPolygon(v, true),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, r * 0.1)
        ..color = swatch.light.withValues(alpha: 0.8),
    );
    canvas.drawCircle(
      c + Offset(-r * 0.35, -r * 0.38),
      r * 0.16,
      Paint()..color = Tokens.textHigh.withValues(alpha: 0.75),
    );
  }

  @override
  bool shouldRepaint(GemKnobPainter old) =>
      old.swatch != swatch || old.glow != glow;
}
