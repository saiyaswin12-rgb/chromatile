import 'package:flutter/widgets.dart';

import '../../core/model/chroma_color.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';

/// Scene `tokens_swatch` (S07): every §3.2 surface token, the §3.3 chroma
/// swatches and a §3.8 type specimen, to check that the colors and fonts
/// render correctly. Laid out at 360 × 800 and scaled to fit.
class TokensSwatchScene extends StatelessWidget {
  const TokensSwatchScene({super.key});

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  static const TextStyle _label = TextStyle(
    fontFamily: Typography.body,
    fontWeight: FontWeight.w600,
    fontSize: 11,
    color: Tokens.textMid,
    letterSpacing: 0.6,
  );

  static const TextStyle _small = TextStyle(
    fontFamily: Typography.body,
    fontWeight: FontWeight.w400,
    fontSize: 9,
    color: Tokens.textMid,
    height: 1.15,
  );

  Widget _chip(Color color, {double w = 76, double h = 30}) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: Tokens.textLow.withValues(alpha: 0.45)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final surfaces = Tokens.surfaces.entries.toList();
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Tokens.bgMid, Tokens.bgDeep],
        ),
      ),
      child: FittedBox(
        child: SizedBox(
          width: 360,
          height: 800,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chromatile tokens',
                  style: Typography.displayBold.copyWith(fontSize: 22),
                ),
                const SizedBox(height: 14),
                const Text('SURFACES  §3.2', style: _label),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final e in surfaces)
                      SizedBox(
                        width: 76,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _chip(e.value),
                            const SizedBox(height: 2),
                            Text(e.key, style: _small, maxLines: 1),
                            Text(
                              _hex(e.value),
                              style: _small.copyWith(color: Tokens.textLow),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'CHROMA  §3.3   base · light · dark · glow',
                  style: _label,
                ),
                const SizedBox(height: 6),
                for (final color in ChromaColor.values) ...[
                  // 56 + 4 × 60 + 3 × 6 = 314 ≤ 328 (360 − 2 × 16).
                  Row(
                    spacing: 6,
                    children: [
                      SizedBox(
                        width: 50,
                        child: Text(
                          color.name,
                          style: Typography.bodyStrong.copyWith(fontSize: 12),
                        ),
                      ),
                      for (final stop in [
                        Tokens.swatch(color).base,
                        Tokens.swatch(color).light,
                        Tokens.swatch(color).dark,
                        Tokens.swatch(color).glow,
                      ])
                        _chip(stop, w: 60, h: 26),
                    ],
                  ),
                  const SizedBox(height: 6),
                ],
                const SizedBox(height: 8),
                const Text('TYPE  §3.8', style: _label),
                const SizedBox(height: 6),
                Text(
                  'CHROMATILE',
                  style: Typography.displayBold.copyWith(fontSize: 30),
                ),
                // Same size, three points on the variable font's wght axis:
                // proves fontVariations is honored (D033).
                Row(
                  spacing: 14,
                  children: [
                    for (final w in const [400.0, 600.0, 800.0])
                      Text(
                        'wght ${w.round()}',
                        style: Typography.displaySemi.copyWith(
                          fontSize: 16,
                          fontVariations: [FontVariation('wght', w)],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Outfit 600 · Daily Puzzle · Journey',
                  style: Typography.bodyStrong,
                ),
                const Text(
                  'Outfit 400 · the quick brown fox 0123456789',
                  style: Typography.bodyRegular,
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FixedDigitText('12,480', style: Typography.score),
                        FixedDigitText('11,111', style: Typography.score),
                      ],
                    ),
                    const SizedBox(width: 12),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'fixed-width\ndigits',
                        style: Typography.caption,
                      ),
                    ),
                  ],
                ),
                const Text('Best 18,240', style: Typography.best),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
