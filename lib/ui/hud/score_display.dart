import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../kit/chroma_icon.dart';

/// The in-game score (BUILD_PLAN §3.8, §6.2): Unbounded 800 at 44 sp in
/// fixed-width digits, with the 2-layer treatment — a fill gradient from
/// `textHigh` to `gold` at 30%, plus a soft `bgGlow` outer glow — and the
/// best score below it with a crown glyph (14 sp, `textMid`).
///
/// [digitScaleY] gives each digit's count-up tick (§4.5); [chase] (0–1) is
/// the best-score chase: a thin gold "ghost line" under the score, filled
/// by how far the run has come through the last 10% before the best.
class ScoreDisplay extends StatelessWidget {
  const ScoreDisplay({
    required this.score,
    required this.best,
    this.digitScaleY,
    this.chase,
    super.key,
  });

  final int score;
  final int best;
  final double Function(int fromRight)? digitScaleY;

  /// Null hides the chase line.
  final double? chase;

  /// The chase progress for [score] against [best]: null outside the last
  /// `Motion.bestChaseWithin` before the best (and from the best on).
  static double? chaseFor(int score, int best) {
    if (best <= 0 || score >= best) return null;
    final from = best * (1 - Motion.bestChaseWithin);
    if (score < from) return null;
    return ((score - from) / (best - from)).clamp(0.0, 1.0);
  }

  static String format(int n) {
    final s = n.toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }

  @override
  Widget build(BuildContext context) {
    final style = Typography.score;
    final digits = format(score);
    final c = chase;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Layer 1: the soft `bgGlow` outer glow.
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
              child: FixedDigitText(
                digits,
                style: style.copyWith(color: Tokens.bgGlow),
                digitScaleY: digitScaleY,
              ),
            ),
            // Layer 2: the fill, `textHigh` → `gold` at 30%.
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (rect) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Tokens.textHigh,
                  Color.lerp(
                    Tokens.textHigh,
                    Tokens.gold,
                    Tokens.scoreGoldAlpha,
                  )!,
                ],
              ).createShader(rect),
              child: FixedDigitText(
                digits,
                style: style,
                digitScaleY: digitScaleY,
              ),
            ),
            if (c != null)
              Positioned(
                left: 6,
                right: 6,
                bottom: -2,
                height: 3,
                child: CustomPaint(painter: _ChasePainter(c)),
              ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            const ChromaIcon(
              ChromaIconKind.crown,
              size: 14,
              color: Tokens.textMid,
            ),
            Text(format(best), style: Typography.best),
          ],
        ),
      ],
    );
  }
}

/// The ghost line: a faint gold track (the best) with the run's gold fill
/// glowing at its head.
class _ChasePainter extends CustomPainter {
  const _ChasePainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    final track = RRect.fromRectAndRadius(Offset.zero & size, r);
    canvas.drawRRect(
      track,
      Paint()..color = Tokens.gold.withValues(alpha: 0.22),
    );
    final w = size.width * progress;
    if (w <= 0) return;
    final fill = Rect.fromLTWH(0, 0, w, size.height);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(fill.inflate(2), r),
        Paint()
          ..color = Tokens.lampWarm.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawRRect(
        RRect.fromRectAndRadius(fill, r),
        Paint()
          ..shader = const LinearGradient(
            colors: [Tokens.goldDeep, Tokens.gold],
          ).createShader(fill),
      );
  }

  @override
  bool shouldRepaint(_ChasePainter old) => old.progress != progress;
}
