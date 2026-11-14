import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import '../../theme/tokens.dart';

/// A glass panel (BUILD_PLAN §6.1): 24 dp corners, a 20-sigma backdrop
/// blur of whatever is behind it, a 1 dp `boardRim` gradient border
/// (lighter at the top, where the lamp light falls) and an inner top
/// highlight.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    required this.child,
    this.padding = const EdgeInsets.all(20),
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(Tokens.panelRadius));
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: Tokens.panelBlur,
          sigmaY: Tokens.panelBlur,
        ),
        child: CustomPaint(
          foregroundPainter: const _PanelEdgePainter(),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Tokens.bgGlow.withValues(alpha: 0.42),
                  Tokens.bgMid.withValues(alpha: 0.62),
                ],
              ),
            ),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

class _PanelEdgePainter extends CustomPainter {
  const _PanelEdgePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(Tokens.panelBorder / 2),
      const Radius.circular(Tokens.panelRadius),
    );
    // 1 dp border: lit along the top, `boardRim` below.
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = Tokens.panelBorder
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(Tokens.boardRim, Tokens.textHigh, 0.35)!,
            Tokens.boardRim,
          ],
        ).createShader(Offset.zero & size),
    );
    // Inner top highlight, brightest toward the lamp (left).
    final y = Tokens.panelBorder + 1.5;
    canvas.drawLine(
      Offset(Tokens.panelRadius * 0.7, y),
      Offset(size.width - Tokens.panelRadius * 0.7, y),
      Paint()
        ..strokeWidth = 1
        ..shader = LinearGradient(
          colors: [
            Tokens.textHigh.withValues(alpha: 0.32),
            Tokens.textHigh.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(0, y - 1, size.width, 2)),
    );
  }

  @override
  bool shouldRepaint(_PanelEdgePainter old) => false;
}
