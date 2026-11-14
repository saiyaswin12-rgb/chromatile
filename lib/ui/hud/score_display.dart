import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../kit/chroma_icon.dart';

/// The in-game score (BUILD_PLAN §3.8, §6.2): Unbounded 800 at 44 sp in
/// fixed-width digits, with the 2-layer treatment — a fill gradient from
/// `textHigh` to `gold` at 30%, plus a soft `bgGlow` outer glow — and the
/// best score below it with a crown glyph (14 sp, `textMid`).
///
/// The count-up animation and the best-score chase arrive with the HUD
/// (S17); this is the static look.
class ScoreDisplay extends StatelessWidget {
  const ScoreDisplay({required this.score, required this.best, super.key});

  final int score;
  final int best;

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            // Layer 1: the soft `bgGlow` outer glow.
            ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
              child: FixedDigitText(
                digits,
                style: style.copyWith(color: Tokens.bgGlow),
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
              child: FixedDigitText(digits, style: style),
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
