import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import '../../core/config/game_config.dart';
import '../../core/engine/game_event.dart';
import '../../core/model/chroma_color.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../board/board_layout.dart';
import 'event_timeline.dart';

/// The line beam of BUILD_PLAN §4.2: a thin light beam in the line's
/// dominant color (`textHigh` light for a line without one) sweeping
/// across the line in `Motion.lineBeam`, outward from the drop center to
/// both ends, then fading over [fadeOut] (D046).
abstract final class LineBeam {
  /// After the sweep, the beam fades out over this long (not a spec value).
  static const Duration fadeOut = Duration(milliseconds: 140);

  /// Core and glow thickness, × cell (not spec values).
  static const double core = 0.10;
  static const double glow = 0.75;

  /// Paints [cue] [u] seconds after it started (board coordinates); a
  /// Prism line gets the [SpectralBeam].
  static void paint(Canvas canvas, BoardLayout layout, BeamCue cue, double u) {
    if (cue.line.isPrism) return SpectralBeam.paint(canvas, layout, cue, u);
    final sweep = Motion.lineBeam.inMicroseconds / 1e6;
    final fade = fadeOut.inMicroseconds / 1e6;
    if (u < 0 || u > sweep + fade) return;
    final reach = Curves.easeOutCubic.transform((u / sweep).clamp(0.0, 1.0));
    final alpha = u <= sweep ? 1.0 : 1 - (u - sweep) / fade;

    const n = GameConfig.boardSize;
    final line = cue.line;
    final first = line.axis == LineAxis.row
        ? layout.cellRect(line.index, 0)
        : layout.cellRect(0, line.index);
    final last = line.axis == LineAxis.row
        ? layout.cellRect(line.index, n - 1)
        : layout.cellRect(n - 1, line.index);
    final from = line.axis == LineAxis.row
        ? layout.cellRect(line.index, cue.from).center
        : layout.cellRect(cue.from, line.index).center;
    final a = Offset.lerp(from, first.center, reach)!;
    final b = Offset.lerp(from, last.center, reach)!;
    final horizontal = line.axis == LineAxis.row;
    final color = line.dominantColor == null
        ? Tokens.textHigh
        : Tokens.swatch(line.dominantColor!).glow;
    final s = layout.cell;

    void band(double thickness, Color c) {
      final r = horizontal
          ? Rect.fromLTRB(
              math.min(a.dx, b.dx) - s / 2,
              from.dy - thickness / 2,
              math.max(a.dx, b.dx) + s / 2,
              from.dy + thickness / 2,
            )
          : Rect.fromLTRB(
              from.dx - thickness / 2,
              math.min(a.dy, b.dy) - s / 2,
              from.dx + thickness / 2,
              math.max(a.dy, b.dy) + s / 2,
            );
      final across = horizontal
          ? (Offset(r.left, r.top), Offset(r.left, r.bottom))
          : (Offset(r.left, r.top), Offset(r.right, r.top));
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(thickness / 2)),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.linear(
            across.$1,
            across.$2,
            [c.withValues(alpha: 0), c, c.withValues(alpha: 0)],
            const [0, 0.5, 1],
          ),
      );
    }

    band(glow * s, color.withValues(alpha: 0.55 * alpha));
    band(
      core * s * 3,
      Color.lerp(color, Tokens.textHigh, 0.7)!.withValues(alpha: 0.95 * alpha),
    );
  }
}

/// The Prism Clear's spectral beam (BUILD_PLAN §4.3): it sweeps the line
/// outward from the drop center over `Motion.prismBeam` as a white core
/// that splits into the 5 chroma bands, like light dispersed by a prism.
/// The bands fan out from the drop center and run parallel after [knee]
/// cells; the split opens over the first 60% of the sweep. Then it fades
/// out over `Motion.prismBeamFade`. Proportions are not spec values (D050).
abstract final class SpectralBeam {
  /// Distance (cells) over which the bands fan out to full spread.
  static const double knee = 2.2;

  /// Distance between neighbouring band centers and a band's thickness,
  /// × cell.
  static const double bandGap = 0.2;
  static const double bandWidth = 0.17;

  static double _secs(Duration d) => d.inMicroseconds / 1e6;

  static void paint(Canvas canvas, BoardLayout layout, BeamCue cue, double u) {
    final sweep = _secs(Motion.prismBeam);
    final fade = _secs(Motion.prismBeamFade);
    if (u < 0 || u > sweep + fade) return;
    final p = (u / sweep).clamp(0.0, 1.0);
    final reach = Curves.easeOutCubic.transform(p);
    final alpha = u <= sweep ? 1.0 : 1 - (u - sweep) / fade;
    final split = Curves.easeInOut.transform((p / 0.6).clamp(0.0, 1.0));

    const n = GameConfig.boardSize;
    final line = cue.line;
    final horizontal = line.axis == LineAxis.row;
    final s = layout.cell;
    Offset at(int k) => horizontal
        ? layout.cellRect(line.index, k).center
        : layout.cellRect(k, line.index).center;
    final from = at(cue.from);
    final dir = horizontal ? const Offset(1, 0) : const Offset(0, 1);
    final normal = horizontal ? const Offset(0, 1) : const Offset(1, 0);
    // The two sweep ends, each reaching half a cell past the end cells.
    final ends = [
      Offset.lerp(from, at(0) - dir * (s / 2), reach)!,
      Offset.lerp(from, at(n - 1) + dir * (s / 2), reach)!,
    ];
    final kneeLen = knee * layout.pitch;
    final lineColor = Tokens.swatch(line.dominantColor!).glow;

    // A soft glow under everything, in the line's color.
    final lo = ends[0];
    final hi = ends[1];
    final glowRect = Rect.fromPoints(
      lo - normal * (s * 0.62),
      hi + normal * (s * 0.62),
    );
    canvas.drawRect(
      glowRect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.linear(
          glowRect.topLeft,
          horizontal ? glowRect.bottomLeft : glowRect.topRight,
          [
            lineColor.withValues(alpha: 0),
            lineColor.withValues(alpha: 0.28 * alpha),
            lineColor.withValues(alpha: 0),
          ],
          const [0, 0.5, 1],
        ),
    );

    for (final end in ends) {
      final len = (end - from).distance;
      if (len < 1) continue;
      final out = (end - from) / len;
      final k1 = math.min(kneeLen, len);
      // White only at the prism point, then the band's own color.
      final white = (0.45 * layout.pitch / len).clamp(0.02, 0.6);
      final stops = [0.0, white, (white * 2.4).clamp(white, 1.0), 1.0];
      // Each chroma band: a ribbon from the drop center that fans out to
      // its offset by the knee, then runs parallel to the sweep's end.
      for (var b = 0; b < ChromaColor.values.length; b++) {
        final sw = Tokens.swatch(ChromaColor.values[b]);
        final offset = (b - 2) * bandGap * s * split;
        final half = bandWidth * s / 2 * (0.4 + 0.6 * split);
        Offset point(double d, double side) {
          final f = math.min(1.0, d / kneeLen);
          return from + out * d + normal * (offset * f + side * half * f);
        }

        final path = Path()
          ..moveTo(from.dx, from.dy)
          ..lineTo(point(k1, -1).dx, point(k1, -1).dy)
          ..lineTo(point(len, -1).dx, point(len, -1).dy)
          ..lineTo(point(len, 1).dx, point(len, 1).dy)
          ..lineTo(point(k1, 1).dx, point(k1, 1).dy)
          ..close();
        // The band itself (opaque, so it stays saturated over the white
        // cell flashes), then an additive sheen in its light color.
        canvas
          ..drawPath(
            path,
            Paint()
              ..shader = ui.Gradient.linear(from, end, [
                Tokens.textHigh.withValues(alpha: 0.95 * alpha),
                Color.lerp(
                  sw.glow,
                  sw.base,
                  0.5,
                )!.withValues(alpha: 0.95 * alpha),
                sw.base.withValues(alpha: 0.92 * alpha),
                sw.base.withValues(alpha: 0.75 * alpha),
              ], stops),
          )
          ..drawPath(
            path,
            Paint()
              ..blendMode = BlendMode.plus
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.05)
              ..shader = ui.Gradient.linear(from, end, [
                Tokens.textHigh.withValues(alpha: 0.5 * alpha),
                sw.light.withValues(alpha: 0.35 * alpha),
                sw.light.withValues(alpha: 0.25 * alpha),
                sw.light.withValues(alpha: 0.15 * alpha),
              ], stops),
          );
      }
      // The white core: bright at the drop center, short, and thinning
      // out as the light splits.
      final coreHalf = s * 0.1 * (1 - 0.6 * split);
      final coreEnd =
          from + out * math.min(len, layout.pitch * (2.4 - 1.6 * split));
      canvas.drawPath(
        Path()
          ..moveTo(
            from.dx + normal.dx * coreHalf,
            from.dy + normal.dy * coreHalf,
          )
          ..lineTo(coreEnd.dx, coreEnd.dy)
          ..lineTo(
            from.dx - normal.dx * coreHalf,
            from.dy - normal.dy * coreHalf,
          )
          ..close(),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.linear(from, coreEnd, [
            Tokens.textHigh.withValues(alpha: alpha),
            Tokens.textHigh.withValues(alpha: 0),
          ]),
      );
    }
    // The prism point: a white bloom at the drop center.
    canvas.drawCircle(
      from,
      s * 0.7,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(from, s * 0.7, [
          Tokens.textHigh.withValues(alpha: 0.85 * alpha * (1 - 0.5 * p)),
          Tokens.textHigh.withValues(alpha: 0),
        ]),
    );
  }
}

/// The Gem Burst's 4 light beams (BUILD_PLAN §4.3): along the gem's 2 rows
/// and 2 columns, from the crystal out to both board edges, in the gem's
/// `glow` with a near-white core. They reach the edges over the first
/// `Motion.burstBeamReach` of `Motion.burstBeams` (`easeOutCubic`) and
/// fade over the rest; they start thick and thin out (D051).
abstract final class BurstBeam {
  /// Core and glow thickness at full strength, × cell (not spec values).
  static const double core = 0.16;
  static const double glow = 0.95;

  static double _secs(Duration d) => d.inMicroseconds / 1e6;

  /// Paints [cue]'s beams [u] seconds after it burst (board coordinates).
  static void paint(Canvas canvas, BoardLayout layout, BurstCue cue, double u) {
    final total = _secs(Motion.burstBeams);
    if (u < 0 || u >= total) return;
    final p = u / total;
    const r = Motion.burstBeamReach;
    final reach = Curves.easeOutCubic.transform((p / r).clamp(0.0, 1.0));
    final alpha = p <= r ? 1.0 : 1 - Curves.easeIn.transform((p - r) / (1 - r));
    final thin = 1 - 0.45 * p;

    const n = GameConfig.boardSize;
    final s = layout.cell;
    final gem = layout.gemRectAt(cue.row, cue.col);
    final c = gem.center;
    final sw = Tokens.swatch(cue.color);
    final coreColor = Color.lerp(sw.glow, Tokens.textHigh, 0.75)!;
    final left = layout.cellRect(0, 0).left - s * 0.5;
    final right = layout.cellRect(0, n - 1).right + s * 0.5;
    final top = layout.cellRect(0, 0).top - s * 0.5;
    final bottom = layout.cellRect(n - 1, 0).bottom + s * 0.5;

    void band(Rect rect, bool horizontal, double thickness, Color color) {
      final across = horizontal
          ? (Offset(rect.left, rect.top), Offset(rect.left, rect.bottom))
          : (Offset(rect.left, rect.top), Offset(rect.right, rect.top));
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(thickness / 2)),
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.linear(
            across.$1,
            across.$2,
            [color.withValues(alpha: 0), color, color.withValues(alpha: 0)],
            const [0, 0.5, 1],
          ),
      );
    }

    // Each beam leaves the crystal at its edge, so the 4 additive beams
    // don't pile up into a white blot over the gem (D051).
    final bands = [
      (glow * s * thin, sw.glow.withValues(alpha: 0.6 * alpha)),
      (core * s * thin, coreColor.withValues(alpha: 0.95 * alpha)),
    ];
    for (final row in [cue.row, cue.row + 1]) {
      final y = layout.cellRect(row, 0).center.dy;
      for (final (from, to) in [(gem.left, left), (gem.right, right)]) {
        final end = from + (to - from) * reach;
        for (final (t, color) in bands) {
          band(
            Rect.fromLTRB(
              math.min(from, end),
              y - t / 2,
              math.max(from, end),
              y + t / 2,
            ),
            true,
            t,
            color,
          );
        }
      }
    }
    for (final col in [cue.col, cue.col + 1]) {
      final x = layout.cellRect(0, col).center.dx;
      for (final (from, to) in [(gem.top, top), (gem.bottom, bottom)]) {
        final end = from + (to - from) * reach;
        for (final (t, color) in bands) {
          band(
            Rect.fromLTRB(
              x - t / 2,
              math.min(from, end),
              x + t / 2,
              math.max(from, end),
            ),
            false,
            t,
            color,
          );
        }
      }
    }
    // The burst point: a white bloom over the crystal.
    canvas.drawCircle(
      c,
      gem.width * 0.75,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          c,
          gem.width * 0.75,
          [
            Tokens.textHigh.withValues(alpha: 0.6 * alpha * (1 - 0.7 * p)),
            sw.glow.withValues(alpha: 0.3 * alpha),
            sw.glow.withValues(alpha: 0),
          ],
          const [0, 0.4, 1],
        ),
    );
  }
}
