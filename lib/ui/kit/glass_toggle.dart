import 'package:flutter/widgets.dart';

import '../../core/model/chroma_color.dart';
import '../../services/audio_service.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import 'audio_scope.dart';
import 'gem_knob.dart';

/// A glass toggle (BUILD_PLAN §6.1): a recessed glass track with a gem
/// knob that slides across and lights up (verdant) when on.
class GlassToggle extends StatelessWidget {
  const GlassToggle({
    required this.value,
    required this.onChanged,
    this.label,
    super.key,
  });

  final bool value;

  /// Null disables the toggle.
  final ValueChanged<bool>? onChanged;
  final String? label;

  static const double width = 58;
  static const double height = 32;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final on = Tokens.swatch(ChromaColor.verdant);
    return Semantics(
      toggled: value,
      enabled: enabled,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                AudioScope.play(context, Sfx.uiTap);
                onChanged!(!value);
              }
            : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.42,
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              children: [
                AnimatedContainer(
                  duration: Motion.modal,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(height / 2),
                    color: value
                        ? on.dark.withValues(alpha: 0.55)
                        : Tokens.cellWell,
                    border: Border.all(
                      color: value
                          ? on.glow.withValues(alpha: 0.7)
                          : Tokens.boardRim,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Tokens.bgDeep.withValues(alpha: 0.7),
                        offset: const Offset(0, 2),
                        blurRadius: 3,
                        spreadRadius: -2,
                      ),
                    ],
                  ),
                ),
                AnimatedAlign(
                  duration: Motion.modal,
                  curve: Curves.easeOutBack,
                  alignment: value
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: SizedBox.square(
                    dimension: height,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: CustomPaint(
                        painter: GemKnobPainter(
                          value ? on : Tokens.swatch(ChromaColor.tide),
                          glow: value ? 1 : 0.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
