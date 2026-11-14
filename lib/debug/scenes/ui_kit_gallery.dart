import 'package:flutter/widgets.dart';

import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/kit/chroma_icon.dart';
import '../../ui/kit/coin_counter.dart';
import '../../ui/kit/glass_button.dart';
import '../../ui/kit/glass_panel.dart';
import '../../ui/kit/glass_slider.dart';
import '../../ui/kit/glass_toggle.dart';
import '../../ui/kit/sky_background.dart';

/// Scene `ui_kit_gallery` (S12): every kit component in every state, on the
/// Living Sky, inside a glass panel so the backdrop blur shows.
class UiKitGalleryScene extends StatelessWidget {
  const UiKitGalleryScene({super.key});

  static void _noop() {}

  @override
  Widget build(BuildContext context) {
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: Typography.caption.copyWith(letterSpacing: 0.8),
      ),
    );
    return SkyBackground(
      child: FittedBox(
        child: SizedBox(
          width: 360,
          height: 800,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'UI kit',
                      style: Typography.displayBold.copyWith(fontSize: 22),
                    ),
                    const Spacer(),
                    const CoinCounter(coins: 12480),
                  ],
                ),
                label('Buttons · normal / pressed / disabled'),
                const Row(
                  spacing: 10,
                  children: [
                    // Three pills must fit 332 dp: 48 dp tall.
                    GlassButton(
                      label: 'PLAY',
                      style: GlassButtonStyle.primary,
                      onTap: _noop,
                      height: 48,
                    ),
                    GlassButton(
                      label: 'PLAY',
                      style: GlassButtonStyle.primary,
                      onTap: _noop,
                      debugPressed: true,
                      height: 48,
                    ),
                    GlassButton(
                      label: 'PLAY',
                      style: GlassButtonStyle.primary,
                      height: 48,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Row(
                  spacing: 10,
                  children: [
                    GlassButton(label: 'Journey', onTap: _noop, height: 44),
                    GlassButton(
                      label: 'Journey',
                      onTap: _noop,
                      height: 44,
                      debugPressed: true,
                    ),
                    GlassButton(label: 'Daily', height: 44),
                  ],
                ),
                const SizedBox(height: 10),
                const Row(
                  spacing: 10,
                  children: [
                    GlassButton(
                      label: 'Shop',
                      icon: ChromaIcon(ChromaIconKind.shop, size: 20),
                      onTap: _noop,
                      height: 44,
                    ),
                    GlassButton(
                      label: 'Replay',
                      icon: ChromaIcon(
                        ChromaIconKind.undo,
                        size: 20,
                        color: Tokens.bgDeep,
                      ),
                      style: GlassButtonStyle.primary,
                      onTap: _noop,
                      height: 44,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                GlassPanel(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Glass panel · icons', style: Typography.bodyStrong),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10, // 6 per row: 6 × 40 + 5 × 10 = 290 ≤ 300
                        runSpacing: 8,
                        children: [
                          for (final k in ChromaIconKind.values)
                            SizedBox(
                              width: 40,
                              child: Column(
                                children: [
                                  ChromaIcon(k, size: 26),
                                  const SizedBox(height: 3),
                                  Text(
                                    k.name,
                                    style: Typography.caption.copyWith(
                                      fontSize: 8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                label('Toggles · on / off / disabled'),
                const Row(
                  spacing: 18,
                  children: [
                    GlassToggle(value: true, onChanged: _ignoreBool),
                    GlassToggle(value: false, onChanged: _ignoreBool),
                    GlassToggle(value: true, onChanged: null),
                  ],
                ),
                label('Sliders · 0 / 50% / 100% / disabled'),
                const GlassSlider(value: 0, onChanged: _ignoreDouble),
                const GlassSlider(value: 0.5, onChanged: _ignoreDouble),
                const GlassSlider(value: 1, onChanged: _ignoreDouble),
                const GlassSlider(value: 0.3, onChanged: null),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static void _ignoreBool(bool _) {}
  static void _ignoreDouble(double _) {}
}
