import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../debug/scene_harness.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import 'chroma_icon.dart';

/// The coin balance (BUILD_PLAN §6.1): a gold glass coin that slowly spins,
/// the amount in fixed-width digits, and a pulse (scale + glow) whenever
/// the amount changes.
class CoinCounter extends StatefulWidget {
  const CoinCounter({required this.coins, this.size = 22, super.key});

  final int coins;
  final double size;

  @override
  State<CoinCounter> createState() => _CoinCounterState();
}

class _CoinCounterState extends State<CoinCounter>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void initState() {
    super.initState();
    if (!SceneClock.isFrozen) _spin.repeat();
  }

  @override
  void didUpdateWidget(CoinCounter old) {
    super.didUpdateWidget(old);
    if (old.coins != widget.coins) _pulse.forward(from: 0);
  }

  @override
  void dispose() {
    _spin.dispose();
    _pulse.dispose();
    super.dispose();
  }

  static String _format(int n) {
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
    final style = Typography.bodyStrong.copyWith(
      fontSize: widget.size * 0.8,
      color: Tokens.gold,
    );
    return Semantics(
      label: '${widget.coins} coins',
      excludeSemantics: true,
      child: AnimatedBuilder(
        animation: Listenable.merge([_spin, _pulse]),
        builder: (context, _) {
          // Pulse: up and back over the controller's run.
          final p = math.sin(_pulse.value * math.pi);
          // The coin turns about its vertical axis: width = |cos|.
          final turn = math.cos(_spin.value * 2 * math.pi);
          return Transform.scale(
            scale: 1 + 0.12 * p,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(
                    0.25 + 0.75 * turn.abs(),
                    1,
                    1,
                  ),
                  child: ChromaIcon(ChromaIconKind.coin, size: widget.size),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    boxShadow: [
                      if (p > 0)
                        BoxShadow(
                          color: Tokens.gold.withValues(alpha: 0.35 * p),
                          blurRadius: 12,
                        ),
                    ],
                  ),
                  child: FixedDigitText(_format(widget.coins), style: style),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
