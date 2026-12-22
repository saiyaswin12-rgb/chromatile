import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../../services/audio_service.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import 'audio_scope.dart';

/// Primary (gold) or secondary (glass).
enum GlassButtonStyle { primary, secondary }

/// A glass pill button (BUILD_PLAN §6.1): radius = height / 2, a
/// translucent `bgGlow` fill with a top specular line (secondary) or a gold
/// gradient with dark text (primary). Pressing sinks it 3 dp while its
/// shadow shrinks (80 ms); releasing springs it back. No Material ink.
class GlassButton extends StatefulWidget {
  const GlassButton({
    required this.label,
    this.onTap,
    this.style = GlassButtonStyle.secondary,
    this.icon,
    this.height = 52,
    this.expand = false,
    this.debugPressed = false,
    this.sound = Sfx.uiTap,
    super.key,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onTap;
  final GlassButtonStyle style;

  /// An optional icon before the label (a `ChromaIcon`).
  final Widget? icon;
  final double height;

  /// Fill the available width instead of hugging the label.
  final bool expand;

  /// Scenes only: draw the pressed state.
  final bool debugPressed;

  /// The §5 UI sound of a tap: `uiTap`, `uiBack` for back/close buttons,
  /// or null for none (S27).
  final Sfx? sound;

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _press = AnimationController.unbounded(
    vsync: this,
    value: widget.debugPressed ? 1 : 0,
  );

  bool get _enabled => widget.onTap != null;

  void _tap() {
    final sound = widget.sound;
    if (sound != null) AudioScope.play(context, sound);
    widget.onTap?.call();
  }

  void _down() {
    if (!_enabled) return;
    _press.animateTo(1, duration: Motion.buttonPress, curve: Curves.easeOut);
  }

  void _up() {
    if (!_enabled) return;
    // Spring back past rest and settle (§6.1 "springs it back").
    _press.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 520, damping: 22),
        _press.value,
        0,
        _press.velocity,
      ),
    );
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final primary = widget.style == GlassButtonStyle.primary;
    final h = widget.height;
    final text = (primary ? Typography.displaySemi : Typography.bodyStrong)
        .copyWith(
          fontSize: h * (primary ? 0.32 : 0.33),
          color: primary ? Tokens.bgDeep : Tokens.textHigh,
        );
    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      excludeSemantics: true,
      // The press look follows the raw pointer, so it sinks the instant a
      // finger lands (a tap recognizer reports tap-down only after its
      // 100 ms press timeout); the GestureDetector decides the tap itself.
      child: Listener(
        onPointerDown: (_) => _down(),
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _enabled ? _tap : null,
          child: Opacity(
            opacity: _enabled ? 1 : 0.42,
            child: AnimatedBuilder(
              animation: _press,
              builder: (context, child) {
                final p = _press.value.clamp(-0.4, 1.0);
                return Transform.translate(
                  offset: Offset(0, Tokens.buttonPressDepth * p),
                  child: Container(
                    height: h,
                    padding: EdgeInsets.symmetric(horizontal: h * 0.5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(h / 2),
                      gradient: primary
                          ? LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Tokens.amber.light,
                                Tokens.gold,
                                Tokens.goldDeep,
                              ],
                              stops: const [0, 0.45, 1],
                            )
                          : LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Tokens.bgGlow.withValues(alpha: 0.62),
                                Tokens.bgGlow.withValues(alpha: 0.34),
                              ],
                            ),
                      border: Border.all(
                        color: primary
                            ? Tokens.gold.withValues(alpha: 0.9)
                            : Tokens.boardRim.withValues(alpha: 0.9),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (primary ? Tokens.goldDeep : Tokens.bgDeep)
                              .withValues(alpha: primary ? 0.55 : 0.6),
                          offset: Offset(0, 5 * (1 - p.clamp(0, 1)) + 1),
                          blurRadius: 14 * (1 - 0.6 * p.clamp(0, 1)),
                        ),
                      ],
                    ),
                    foregroundDecoration: _SpecularLine(h),
                    child: child,
                  ),
                );
              },
              child: Row(
                mainAxisSize: widget.expand
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 10,
                children: [
                  ?widget.icon,
                  Text(widget.label, style: text, maxLines: 1),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The top specular line of the glass pill (§6.1).
class _SpecularLine extends Decoration {
  const _SpecularLine(this.height);

  final double height;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _SpecularPainter(height);
}

class _SpecularPainter extends BoxPainter {
  _SpecularPainter(this.height);

  final double height;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size!;
    final inset = height * 0.32;
    final y = offset.dy + height * 0.16;
    canvas.drawLine(
      Offset(offset.dx + inset, y),
      Offset(offset.dx + size.width - inset, y),
      Paint()
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..shader =
            LinearGradient(
              colors: [
                Tokens.textHigh.withValues(alpha: 0.75),
                Tokens.textHigh.withValues(alpha: 0.05),
              ],
            ).createShader(
              Rect.fromLTWH(
                offset.dx + inset,
                y - 1,
                size.width - 2 * inset,
                2,
              ),
            ),
    );
  }
}
