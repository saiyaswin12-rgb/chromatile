import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';

import '../../core/engine/run_stats.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../kit/chroma_icon.dart';
import '../kit/glass_button.dart';
import '../kit/glass_panel.dart';
import 'score_display.dart';

/// The basic results card (BUILD_PLAN §4.6, §6.4, S17): the run's score
/// (counting up), the best-score comparison — NEW BEST, "312 short of your
/// best" within 15%, or the best — the run's stats, and Replay (primary)
/// and Home. The full Results screen (coins, ×2) comes in S30; Home is
/// disabled until there is a Home screen (S28/S29).
class ResultsCard extends StatelessWidget {
  const ResultsCard({
    required this.score,
    required this.shownScore,
    required this.runBest,
    required this.stats,
    required this.onReplay,
    this.onHome,
    super.key,
  });

  /// The final score.
  final int score;

  /// The score shown now (the count-up).
  final int shownScore;

  /// The best score before this run.
  final int runBest;
  final RunStats stats;
  final VoidCallback onReplay;
  final VoidCallback? onHome;

  bool get isNewBest => runBest > 0 && score > runBest;

  /// "N short of your best" when the run ended within
  /// `Motion.resultsCloseWithin` below the best, else null.
  static String? closeLine(int score, int best) {
    if (best <= 0 || score >= best) return null;
    if (score < best * (1 - Motion.resultsCloseWithin)) return null;
    return '${ScoreDisplay.format(best - score)} short of your best';
  }

  @override
  Widget build(BuildContext context) {
    final close = closeLine(score, runBest);
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'OUT OF MOVES',
            style: Typography.displaySemi.copyWith(
              fontSize: 13,
              color: Tokens.textMid,
              letterSpacing: 2.4,
            ),
          ),
          const SizedBox(height: 10),
          _BigScore(ScoreDisplay.format(shownScore)),
          const SizedBox(height: 8),
          if (isNewBest)
            const _NewBestPill()
          else ...[
            if (close != null)
              Text(
                close,
                style: Typography.bodyStrong.copyWith(color: Tokens.gold),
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
                Text(
                  ScoreDisplay.format(runBest > score ? runBest : score),
                  style: Typography.best,
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          _StatRow('Lines', stats.lines),
          _StatRow('Prism lines', stats.prismLines),
          _StatRow('7/8 near-misses', stats.nearMisses),
          _StatRow('Gems burst', stats.gemsBurst),
          _StatRow('Best streak', stats.bestStreak, last: true),
          const SizedBox(height: 20),
          Row(
            spacing: 12,
            children: [
              Expanded(
                flex: 3,
                child: GlassButton(
                  label: 'Replay',
                  style: GlassButtonStyle.primary,
                  expand: true,
                  onTap: onReplay,
                ),
              ),
              Expanded(
                flex: 2,
                child: GlassButton(label: 'Home', expand: true, onTap: onHome),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The final score: the HUD's score treatment at 52 sp.
class _BigScore extends StatelessWidget {
  const _BigScore(this.digits);

  final String digits;

  @override
  Widget build(BuildContext context) {
    final style = Typography.score.copyWith(fontSize: 52);
    return Stack(
      alignment: Alignment.center,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: FixedDigitText(
            digits,
            style: style.copyWith(color: Tokens.bgGlow),
          ),
        ),
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Tokens.textHigh,
              Color.lerp(Tokens.textHigh, Tokens.gold, Tokens.scoreGoldAlpha)!,
            ],
          ).createShader(rect),
          child: FixedDigitText(digits, style: style),
        ),
      ],
    );
  }
}

class _NewBestPill extends StatelessWidget {
  const _NewBestPill();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.all(Radius.circular(14)),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Tokens.gold, Tokens.goldDeep],
        ),
        boxShadow: [
          BoxShadow(
            color: Tokens.lampWarm.withValues(alpha: 0.35),
            blurRadius: 14,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            const ChromaIcon(
              ChromaIconKind.crown,
              size: 14,
              color: Tokens.bgDeep,
            ),
            Text(
              'NEW BEST',
              style: Typography.displaySemi.copyWith(
                fontSize: 13,
                color: Tokens.bgDeep,
                letterSpacing: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.label, this.value, {this.last = false});

  final String label;
  final int value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(
                  color: Tokens.boardRim.withValues(alpha: 0.7),
                ),
              ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Typography.bodyRegular.copyWith(
                  fontSize: 15,
                  color: Tokens.textMid,
                ),
              ),
            ),
            Text(
              ScoreDisplay.format(value),
              style: Typography.displaySemi.copyWith(fontSize: 16),
            ),
          ],
        ),
      ),
    );
  }
}
