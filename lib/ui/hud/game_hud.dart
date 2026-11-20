import 'package:flutter/widgets.dart';

import '../../game/score_ticker.dart';
import '../kit/chroma_icon.dart';
import '../kit/coin_counter.dart';
import 'score_display.dart';

/// The top HUD (BUILD_PLAN §6.2): pause on the left, the score with the
/// best below it in the center, coins on the right. [leftHanded] mirrors
/// it. The score follows [ticker] (the §4.5 count-up and digit ticks) and
/// shows the best-score chase line against [runBest]. The pause menu
/// arrives in S30.
class GameHud extends StatelessWidget {
  const GameHud({
    required this.ticker,
    required this.best,
    this.runBest = 0,
    this.coins = 0,
    this.leftHanded = false,
    this.onPause,
    super.key,
  });

  final ScoreTicker ticker;

  /// The best score shown under the score.
  final int best;

  /// The best this run is chasing (the chase line's target).
  final int runBest;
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
          child: ListenableBuilder(
            listenable: ticker,
            builder: (context, _) {
              final score = ticker.value;
              return ScoreDisplay(
                score: score,
                best: score > best ? score : best,
                digitScaleY: ticker.digitScaleY,
                chase: ScoreDisplay.chaseFor(score, runBest),
              );
            },
          ),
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
