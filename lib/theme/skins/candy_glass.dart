import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../core/model/chroma_color.dart';
import '../tokens.dart';
import 'block_skin.dart';
import 'chroma_glyphs.dart';

/// "Candied Glass", the default skin (BUILD_PLAN §3.4): hand-blown glass lit
/// from inside, with the light of one warm lamp at the top-left.
///
/// Layers, bottom to top: 0 cast light, 1 drop shadow (under), 2 body,
/// 3 inner glow, 4 bevel, 5 specular streak, the hand-blown imperfections
/// (air bubbles, swirl) and 7 the colorblind glyph (body). Layer 6, the
/// caustic shimmer, is live (S10).
final class CandyGlass extends BlockSkin {
  const CandyGlass();

  static final Map<(ChromaColor, int), BlockVariant> _variants = {};

  @override
  String get id => 'candyGlass';

  @override
  BlockVariant variant(ChromaColor color, int variant) => _variants.putIfAbsent(
    (color, variant),
    () => BlockVariant.generate(color, variant),
  );

  static double _sigma(double blurRadius) => blurRadius * 0.57735 + 0.5;

  @override
  void paintUnderLayers(
    Canvas canvas,
    double s,
    ChromaColor color, {
    required int variant,
  }) {
    final sw = Tokens.swatch(color);
    final shape = this.variant(color, variant).shape(s);

    // Layer 0, cast light: a soft pool of `glow` on the surface, offset
    // away from the lamp (down-right).
    canvas.drawRRect(
      shape.shift(Tokens.castLightOffset * s),
      Paint()
        ..color = sw.glow.withValues(alpha: Tokens.castLightAlpha)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          _sigma(Tokens.castLightBlur * s),
        ),
    );

    // Layer 1, drop shadow.
    canvas.drawRRect(
      shape.shift(Tokens.dropShadowOffset * s),
      Paint()
        ..color = sw.dark.withValues(alpha: Tokens.dropShadowAlpha)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          _sigma(Tokens.dropShadowBlur * s),
        ),
    );
  }

  @override
  void paintBodyLayers(
    Canvas canvas,
    double s,
    ChromaColor color, {
    required int variant,
    bool glyph = false,
  }) {
    final sw = Tokens.swatch(color);
    final v = this.variant(color, variant);
    final shape = v.shape(s);
    final box = Offset.zero & Size(s, s);

    canvas.save();
    canvas.clipRRect(shape);

    // Layer 2, body: light 0% → base 45% → dark 100%, top to bottom.
    canvas.drawRect(
      box,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, s), [
          sw.light,
          sw.base,
          sw.dark,
        ], Tokens.bodyStops),
    );

    // Layer 3, inner glow: lit from inside.
    canvas.drawRect(
      box,
      Paint()
        ..shader = ui.Gradient.radial(
          box.center,
          s / 2,
          [
            sw.glow.withValues(alpha: Tokens.innerGlowAlpha),
            sw.glow.withValues(alpha: 0),
          ],
          [0, Tokens.innerGlowRadius],
        ),
    );

    // Transmitted light: lamp light passing through the glass gathers in a
    // soft spot inside the lower right, opposite the lamp — the cue that
    // reads as translucent glass rather than opaque candy (D038).
    // Its colour is the swatch's own `glow`: a jewel-like core.
    canvas.drawRect(
      box,
      Paint()
        ..shader = ui.Gradient.radial(Offset(0.70 * s, 0.76 * s), 0.36 * s, [
          Color.lerp(sw.glow, sw.light, 0.35)!.withValues(alpha: 0.34),
          sw.glow.withValues(alpha: 0),
        ]),
    );

    // Hand-blown imperfections, inside the glass: the internal swirl, with
    // a pale cane thread running beside it like the threads drawn into
    // blown glass (D038)…
    final sp = [for (final p in v.swirl) p * s];
    final swirl = Path()
      ..moveTo(sp[0].dx, sp[0].dy)
      ..cubicTo(sp[1].dx, sp[1].dy, sp[2].dx, sp[2].dy, sp[3].dx, sp[3].dy);
    canvas.drawPath(
      swirl,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = Tokens.swirlWidth * s
        ..color = sw.dark.withValues(alpha: Tokens.swirlAlpha),
    );
    canvas.drawPath(
      swirl.shift(Offset(-0.035 * s, -0.035 * s)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = Tokens.swirlWidth * s * 0.55
        ..color = sw.light.withValues(alpha: 0.28),
    );
    // …and trapped air bubbles, each with a thin dark crescent on the lower
    // right (lit from the top-left).
    for (final (c, r) in v.bubbles) {
      final centre = c * s;
      final radius = r * s;
      canvas.drawCircle(
        centre,
        radius,
        Paint()..color = sw.light.withValues(alpha: Tokens.bubbleAlpha),
      );
      // A bubble only a pixel or two across can't show a crescent: it
      // would read as a dark speck, so the crescent fades in with size.
      final crescent = 0.45 * ((radius - 1.5) / 3).clamp(0.0, 1.0);
      if (crescent > 0) {
        canvas.drawArc(
          Rect.fromCircle(center: centre, radius: radius * 0.86),
          -0.15 * math.pi,
          0.8 * math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = radius * 0.26
            ..color = sw.dark.withValues(alpha: crescent),
        );
      }
    }

    // Layer 5, specular streak: a capsule across the top 30%, brightest at
    // its left (lamp) end, `light` blended with `textHigh`, tinted toward
    // `lampWarm`, fading downward.
    _paintSpecular(canvas, s, sw, v);

    canvas.restore();

    // Layer 4, bevel: an inset stroke, lit top-left, shaded bottom-right.
    final bevel = Tokens.bevelWidth * s;
    canvas.drawRRect(
      shape.deflate(bevel / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = bevel
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(s, s),
          [
            sw.light.withValues(alpha: Tokens.bevelLightAlpha),
            sw.light.withValues(alpha: Tokens.bevelLightAlpha * 0.5),
            sw.dark.withValues(alpha: Tokens.bevelDarkAlpha * 0.5),
            sw.dark.withValues(alpha: Tokens.bevelDarkAlpha),
          ],
          const [0, 0.42, 0.58, 1],
        ),
    );

    // Edge catch: the rim's outer top-left edge catches the lamp in a thin
    // bright line that fades out along the top and left sides.
    final edge = math.max(1.0, 0.022 * s);
    canvas.drawRRect(
      shape.deflate(edge / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = edge
        ..shader = ui.Gradient.linear(Offset.zero, Offset(s * 0.62, s * 0.62), [
          Tokens.textHigh.withValues(alpha: 0.55),
          Tokens.textHigh.withValues(alpha: 0),
        ]),
    );

    // Layer 7, colorblind glyph: `dark` at 60%, embossed (a light edge up
    // and left, toward the lamp).
    if (glyph) {
      final path = ChromaGlyphs.pathFor(
        color,
        Tokens.glyphSize * s,
      ).shift(box.center);
      final emboss = math.max(1.0, s * 0.02);
      canvas.drawPath(
        path.shift(Offset(-emboss, -emboss)),
        Paint()..color = sw.light.withValues(alpha: 0.55),
      );
      canvas.drawPath(
        path,
        Paint()..color = sw.dark.withValues(alpha: Tokens.glyphAlpha),
      );
    }
  }

  void _paintSpecular(
    Canvas canvas,
    double s,
    ChromaSwatch sw,
    BlockVariant v,
  ) {
    final inset = Tokens.specularInset * s;
    final top = inset * 0.7;
    final height = Tokens.specularHeight * s - top;
    final width = (s - 2 * inset) * v.specularLength;
    final rect = Rect.fromLTWH(inset, top, width, height);
    // Mostly textHigh: the body's top is already the pale `light` stop, so
    // the streak must be near-white to read at all.
    final white = Color.lerp(sw.light, Tokens.textHigh, 0.85)!;
    final warm = Color.lerp(white, Tokens.lampWarm, Tokens.specularLampTint)!;

    canvas.save();
    // Tilt around the capsule's centre.
    canvas.translate(rect.center.dx, rect.center.dy);
    canvas.rotate(v.specularTiltDegrees * math.pi / 180);
    canvas.translate(-rect.center.dx, -rect.center.dy);
    final capsule = RRect.fromRectAndRadius(rect, Radius.circular(height / 2));
    canvas.saveLayer(rect.inflate(2), Paint());
    // Vertical fade: 55% over the top half, then down to 0 at the bottom
    // (a crisp top edge reads as a reflection, not a haze).
    canvas.drawRRect(
      capsule,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          [
            warm.withValues(alpha: Tokens.specularAlpha),
            warm.withValues(alpha: Tokens.specularAlpha),
            warm.withValues(alpha: 0),
          ],
          const [0, 0.45, 1],
        ),
    );
    // The lamp's glint at the bright end of the streak.
    canvas.drawCircle(
      Offset(rect.left + height * 0.55, rect.top + height * 0.38),
      height * 0.26,
      Paint()
        ..color = Tokens.textHigh.withValues(alpha: 0.75)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, height * 0.08),
    );
    // Brightest at the left (lamp) end: mask the right side down.
    canvas.drawRect(
      rect.inflate(2),
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(rect.centerLeft, rect.centerRight, const [
          Color(0xFFFFFFFF),
          Color(0x73FFFFFF),
        ]),
    );
    canvas.restore();
    canvas.restore();
  }

  @override
  void paintGhost(Canvas canvas, Rect cell, ChromaColor color, double pulse) {
    final sw = Tokens.swatch(color);
    final shape = RRect.fromRectAndRadius(
      cell,
      Radius.circular(Tokens.cellRadius * cell.width),
    );
    canvas.drawRRect(
      shape,
      Paint()..color = sw.base.withValues(alpha: Tokens.ghostAlpha),
    );
    canvas.drawRRect(
      shape.deflate(Tokens.ghostOutlineWidth / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = Tokens.ghostOutlineWidth
        ..color = sw.glow.withValues(alpha: 0.45 + 0.45 * pulse.clamp(0, 1))
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 1.5),
    );
  }
}
