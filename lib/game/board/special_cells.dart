import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../core/gen/rng.dart';
import '../../core/model/cell.dart';
import '../../core/model/chroma_color.dart';
import '../../theme/tokens.dart';

/// Ice, stone and cracked stone (BUILD_PLAN §3.5), baked per cell size: two
/// seeded variants of each in one image, drawn with one `drawAtlas` call.
/// The ice's breathing cold fog is the only live part ([paintIceFog]).
final class SpecialCellAtlas {
  SpecialCellAtlas._(this.cellPx, this.image);

  /// Kinds this atlas draws, in sprite-row order.
  static const List<CellKind> kinds = [
    CellKind.ice,
    CellKind.stone,
    CellKind.stoneCracked,
  ];

  static const int variants = 2;

  /// Bakes the sprites for cells of [cellPx] physical pixels.
  factory SpecialCellAtlas.bake(int cellPx) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final s = cellPx.toDouble();
    for (final (row, kind) in kinds.indexed) {
      for (var v = 0; v < variants; v++) {
        canvas.save();
        canvas.translate(v * s, row * s);
        canvas.clipRect(Rect.fromLTWH(0, 0, s, s));
        switch (kind) {
          case CellKind.ice:
            _paintIce(canvas, s, v);
          case CellKind.stone:
            _paintStone(canvas, s, v, cracked: false);
          case CellKind.stoneCracked:
            _paintStone(canvas, s, v, cracked: true);
          default:
            break;
        }
        canvas.restore();
      }
    }
    final image = recorder.endRecording().toImageSync(
      cellPx * variants,
      cellPx * kinds.length,
    );
    return SpecialCellAtlas._(cellPx, image);
  }

  final int cellPx;
  final ui.Image image;

  static SpecialCellAtlas? _cached;

  /// The atlas for [cellPx], re-baked when the cell size changes.
  static SpecialCellAtlas forCellPx(int cellPx) {
    final hit = _cached;
    if (hit != null && hit.cellPx == cellPx) return hit;
    hit?.image.dispose();
    return _cached = SpecialCellAtlas.bake(cellPx);
  }

  /// Draws [cells] (kind, rect in logical px, variant).
  void draw(Canvas canvas, List<(CellKind, Rect, int)> cells) {
    if (cells.isEmpty) return;
    final transforms = <RSTransform>[];
    final rects = <Rect>[];
    final s = cellPx.toDouble();
    for (final (kind, rect, v) in cells) {
      final row = kinds.indexOf(kind);
      if (row < 0) continue;
      transforms.add(
        RSTransform.fromComponents(
          rotation: 0,
          scale: rect.width / s,
          anchorX: 0,
          anchorY: 0,
          translateX: rect.left,
          translateY: rect.top,
        ),
      );
      rects.add(Rect.fromLTWH((v % variants) * s, row * s, s, s));
    }
    canvas.drawAtlas(
      image,
      transforms,
      rects,
      null,
      null,
      null,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  static RRect _shape(double s) => RRect.fromRectAndRadius(
    Rect.fromLTWH(0, 0, s, s),
    Radius.circular(Tokens.cellRadius * s),
  );

  /// Frosted pale-blue glass with fractal frost cracks.
  static void _paintIce(Canvas canvas, double s, int variant) {
    final rng = Rng(7100 + variant);
    final shape = _shape(s);
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, s), [
          Tokens.ice.withValues(alpha: Tokens.iceAlpha + 0.20),
          Tokens.ice.withValues(alpha: Tokens.iceAlpha - 0.10),
        ]),
    );
    canvas.save();
    canvas.clipRRect(shape);
    // A cold inner glow, so it reads as ice and not as grey glass.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, s, s),
      Paint()
        ..shader = ui.Gradient.radial(Offset(s * 0.45, s * 0.4), s * 0.7, [
          Tokens.swatch(ChromaColor.tide).light.withValues(alpha: 0.35),
          Tokens.swatch(ChromaColor.tide).light.withValues(alpha: 0),
        ]),
    );
    // Frost: fine bright grains.
    final grain = Paint()..color = Tokens.textHigh.withValues(alpha: 0.22);
    for (var i = 0; i < 70; i++) {
      canvas.drawCircle(
        Offset(rng.nextDouble() * s, rng.nextDouble() * s),
        s * (0.006 + 0.012 * rng.nextDouble()),
        grain,
      );
    }
    // Fractal frost cracks: branching from two seeds.
    final crack = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = Tokens.textHigh.withValues(alpha: 0.55);
    void branch(Offset p, double angle, double length, int depth) {
      if (depth == 0 || length < s * 0.03) return;
      final q = p + Offset(math.cos(angle), math.sin(angle)) * length;
      crack.strokeWidth = math.max(1, s * 0.012 * depth / 3);
      canvas.drawLine(p, q, crack);
      for (var k = 0; k < 2; k++) {
        branch(
          q,
          angle + (rng.nextDouble() - 0.5) * 1.6,
          length * (0.45 + 0.25 * rng.nextDouble()),
          depth - 1,
        );
      }
    }

    for (var k = 0; k < 2; k++) {
      branch(
        Offset(
          s * (0.2 + 0.6 * rng.nextDouble()),
          s * (0.2 + 0.6 * rng.nextDouble()),
        ),
        rng.nextDouble() * 2 * math.pi,
        s * 0.32,
        4,
      );
    }
    canvas.restore();
    // A cold rim, lit top-left.
    canvas.drawRRect(
      shape.deflate(s * 0.03),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.05
        ..shader = ui.Gradient.linear(Offset.zero, Offset(s, s), [
          Tokens.textHigh.withValues(alpha: 0.65),
          Tokens.ice.withValues(alpha: 0.15),
        ]),
    );
  }

  /// Dark basalt with a rough grain; cracked stone adds glowing gold cracks.
  static void _paintStone(
    Canvas canvas,
    double s,
    int variant, {
    required bool cracked,
  }) {
    final rng = Rng(7300 + variant);
    final shape = _shape(s);
    canvas.drawRRect(
      shape,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(s, s), [
          Color.lerp(Tokens.stoneLight, Tokens.textMid, 0.14)!,
          Tokens.stoneDark,
        ]),
    );
    canvas.save();
    canvas.clipRRect(shape);
    // Rough basalt grain: dark pits and pale flecks.
    for (var i = 0; i < 90; i++) {
      final light = rng.nextDouble() < 0.4;
      canvas.drawCircle(
        Offset(rng.nextDouble() * s, rng.nextDouble() * s),
        s * (0.008 + 0.03 * rng.nextDouble() * rng.nextDouble()),
        Paint()
          ..color = (light ? Tokens.textMid : Tokens.bgDeep).withValues(
            alpha: light ? 0.10 : 0.35,
          ),
      );
    }
    if (cracked) {
      // Gold cracks glowing from inside: a soft glow under a bright line.
      final path = Path();
      var p = Offset(s * (0.15 + 0.2 * rng.nextDouble()), 0);
      path.moveTo(p.dx, p.dy);
      while (p.dy < s) {
        p += Offset(
          (rng.nextDouble() - 0.4) * s * 0.28,
          s * (0.12 + 0.1 * rng.nextDouble()),
        );
        path.lineTo(p.dx, p.dy);
      }
      final spurFrom = Offset(s * 0.3 + rng.nextDouble() * s * 0.3, s * 0.5);
      path
        ..moveTo(spurFrom.dx, spurFrom.dy)
        ..lineTo(s * 0.92, s * (0.35 + 0.2 * rng.nextDouble()));
      final gold = Tokens.gold.withValues(alpha: Tokens.stoneCrackAlpha);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.09
          ..color = gold.withValues(alpha: 0.35)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.05),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, s * 0.03)
          ..strokeJoin = StrokeJoin.round
          ..color = gold,
      );
    }
    canvas.restore();
    // Chiselled edge: lit top-left, dark bottom-right.
    canvas.drawRRect(
      shape.deflate(s * 0.03),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.05
        ..shader = ui.Gradient.linear(Offset.zero, Offset(s, s), [
          Tokens.textMid.withValues(alpha: 0.55),
          Tokens.bgDeep.withValues(alpha: 0.55),
        ]),
    );
  }

  /// The ice's cold fog, breathing slowly (live, over the baked sprite).
  static void paintIceFog(Canvas canvas, Rect cell, Duration time, int seed) {
    final t = time.inMicroseconds / 1e6;
    final breath = 0.5 + 0.5 * math.sin(2 * math.pi * t / _fogCycle + seed);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        cell,
        Radius.circular(Tokens.cellRadius * cell.width),
      ),
      Paint()
        ..shader = ui.Gradient.radial(
          cell.center + Offset(0, cell.height * 0.1),
          cell.width * 0.7,
          [
            Tokens.textHigh.withValues(alpha: 0.10 + 0.12 * breath),
            Tokens.textHigh.withValues(alpha: 0),
          ],
        ),
    );
  }

  /// Seconds per fog breath. §3.5 only says "breathes slowly", so this is
  /// not a spec value (D040).
  static const double _fogCycle = 3.6;

  @visibleForTesting
  static void clearCache() {
    _cached?.image.dispose();
    _cached = null;
  }
}
