import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../core/model/chroma_color.dart';

/// The colorblind glyphs of BUILD_PLAN §2.2 as vector paths, so color is
/// never the only signal: ember ▲, amber ●, verdant ◆, tide ≈ (two waves),
/// orchid ★ (4-point star).
abstract final class ChromaGlyphs {
  /// The glyph of [color], centred on the origin, fitting a box of side
  /// [size]. Filled glyphs are closed paths; tide's waves are a stroke
  /// outline turned into a filled path, so every glyph fills the same way.
  static Path pathFor(ChromaColor color, double size) => switch (color) {
    ChromaColor.ember => _triangle(size),
    ChromaColor.amber => _circle(size),
    ChromaColor.verdant => _diamond(size),
    ChromaColor.tide => _waves(size),
    ChromaColor.orchid => _star4(size),
  };

  /// Equilateral, as wide as the box (so its height is √3/2 of it), with
  /// its centroid on the origin.
  static Path _triangle(double s) {
    final w = s;
    final h = s * math.sqrt(3) / 2;
    return Path()
      ..moveTo(0, -h * 0.58)
      ..lineTo(w / 2, h * 0.42)
      ..lineTo(-w / 2, h * 0.42)
      ..close();
  }

  static Path _circle(double s) =>
      Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: s * 0.42));

  static Path _diamond(double s) {
    final r = s * 0.5;
    return Path()
      ..moveTo(0, -r)
      ..lineTo(r * 0.78, 0)
      ..lineTo(0, r)
      ..lineTo(-r * 0.78, 0)
      ..close();
  }

  /// Two stacked sine waves, each a thick band (filled outline).
  static Path _waves(double s) {
    final path = Path();
    final w = s * 0.5;
    final amp = s * 0.09;
    final band = s * 0.13;
    for (final dy in [-s * 0.17, s * 0.17]) {
      final top = <Offset>[];
      final bottom = <Offset>[];
      const steps = 16;
      for (var i = 0; i <= steps; i++) {
        final x = -w + 2 * w * i / steps;
        final y = dy + math.sin(i / steps * 2 * math.pi) * amp;
        top.add(Offset(x, y - band / 2));
        bottom.add(Offset(x, y + band / 2));
      }
      path.addPolygon([...top, ...bottom.reversed], true);
    }
    return path;
  }

  /// A 4-point star with slim, concave arms.
  static Path _star4(double s) {
    final outer = s * 0.5;
    final inner = s * 0.17;
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final r = i.isEven ? outer : inner;
      final a = -math.pi / 2 + i * math.pi / 4;
      final p = Offset(math.cos(a) * r, math.sin(a) * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }
}
