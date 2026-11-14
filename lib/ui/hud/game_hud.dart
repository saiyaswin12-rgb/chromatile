import 'package:flutter/widgets.dart';

import '../kit/chroma_icon.dart';
import '../kit/coin_counter.dart';
import 'score_display.dart';

/// The top HUD (BUILD_PLAN §6.2): pause on the left, the score with the
/// best below it in the center, coins on the right. [leftHanded] mirrors
/// it. The count-up, floating score and best chase arrive in S17; the
/// pause menu in S30.
class GameHud extends StatelessWidget {
  const GameHud({
    required this.score,
    required this.best,
    this.coins = 0,
    this.leftHanded = false,
    this.onPause,
    super.key,
  });

  final int score;
  final int best;
  final int coins;
  final bool leftHanded;
  final VoidCallback? onPause;

  @override
  Widget build(BuildContext context) {
    final pause = Semantics(
      button: true,
      label: 'Pause',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPause,
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Align(
            alignment: Alignment.topCenter,
            child: ChromaIcon(ChromaIconKind.pause, size: 26),
          ),
        ),
      ),
    );
    final coin = SizedBox(
      height: 44,
      child: Align(
        alignment: Alignment.topCenter,
        child: CoinCounter(coins: coins, size: 18),
      ),
    );
    final side = [
      pause,
      Expanded(
        // A short HUD band (landscape, small phones) shrinks the score
        // rather than overflowing it.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: ScoreDisplay(score: score, best: best),
        ),
      ),
      coin,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: leftHanded ? side.reversed.toList() : side,
      ),
    );
  }
}
