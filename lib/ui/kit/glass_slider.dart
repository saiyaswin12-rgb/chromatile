import 'package:flutter/widgets.dart';

import '../../core/model/chroma_color.dart';
import '../../theme/tokens.dart';
import 'gem_knob.dart';

/// A glass slider (BUILD_PLAN §6.1): a recessed track, a lit amber fill up
/// to the value and a gem knob you drag (or tap to jump).
class GlassSlider extends StatelessWidget {
  const GlassSlider({
    required this.value,
    required this.onChanged,
    this.label,
    super.key,
  });

  /// 0–1.
  final double value;

  /// Null disables the slider.
  final ValueChanged<double>? onChanged;
  final String? label;

  static const double height = 34;
  static const double knob = 28;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final v = value.clamp(0.0, 1.0);
    return Semantics(
      slider: true,
      enabled: enabled,
      label: label,
      value: '${(v * 100).round()}%',
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          void set(double x) =>
              onChanged?.call(((x - knob / 2) / (w - knob)).clamp(0.0, 1.0));
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled ? (d) => set(d.localPosition.dx) : null,
            onHorizontalDragUpdate: enabled
                ? (d) => set(d.localPosition.dx)
                : null,
            child: Opacity(
              opacity: enabled ? 1 : 0.42,
              child: SizedBox(
                height: height,
                child: CustomPaint(
                  painter: _SliderPainter(v),
                  child: Align(
                    alignment: Alignment(v * 2 - 1, 0),
                    child: SizedBox.square(
                      dimension: knob,
                      child: CustomPaint(
                        painter: GemKnobPainter(
                          Tokens.swatch(ChromaColor.amber),
                          glow: 0.4 + 0.6 * v,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SliderPainter extends CustomPainter {
  const _SliderPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = GlassSlider.knob / 2;
    final track = RRect.fromLTRBR(
      inset,
      size.height / 2 - 4,
      size.width - inset,
      size.height / 2 + 4,
      const Radius.circular(4),
    );
    canvas.drawRRect(track, Paint()..color = Tokens.cellWell);
    canvas.drawRRect(
      track,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Tokens.boardRim,
    );
    final amber = Tokens.swatch(ChromaColor.amber);
    final end = inset + (size.width - 2 * inset) * value;
    if (end > inset) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          inset,
          track.top,
          end,
          track.bottom,
          const Radius.circular(4),
        ),
        Paint()
          ..shader = LinearGradient(
            colors: [amber.dark, amber.base, amber.glow],
          ).createShader(Rect.fromLTRB(inset, track.top, end, track.bottom)),
      );
    }
  }

  @override
  bool shouldRepaint(_SliderPainter old) => old.value != value;
}
