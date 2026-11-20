import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import '../../core/config/game_config.dart';
import '../../core/engine/game_event.dart';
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

  /// Paints [cue] [u] seconds after it started (board coordinates).
  static void paint(Canvas canvas, BoardLayout layout, BeamCue cue, double u) {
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
