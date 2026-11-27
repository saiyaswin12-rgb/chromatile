// Seeded Phase 4 play-test scenarios (S24 step 5). Pure Dart, shared by the
// integration test and `tool/playtest_seeds.dart` (which picks the seeds).
import 'package:chromatile/core/core.dart';

/// The Color Alchemy moments a P4 play-test run must show while it is still
/// being played by real drags.
enum P4Moment { prismClear, gemChain, prismPiece, streak4 }

/// The moments [result] (the move played from [before]) contains.
Set<P4Moment> momentsOf(
  GameState before,
  BotMove move,
  ResolutionResult result,
) {
  return {
    if (result.prismLines > 0) P4Moment.prismClear,
    if (result.maxChainDepth >= 2) P4Moment.gemChain,
    if (before.tray[move.slot]!.isPrism) P4Moment.prismPiece,
    for (final e in result.eventsOf<StreakChanged>())
      if (e.to >= 4) P4Moment.streak4,
  };
}

/// Plays the heuristic bot headless from [seed] for at most [maxMoves]
/// moves; returns the move index at which each moment first happened.
Map<P4Moment, int> firstMoments(int seed, int maxMoves) {
  final engine = GameEngine();
  final bot = BotPlayer.heuristic();
  var state = engine.newGame(seed: seed);
  final first = <P4Moment, int>{};
  for (var i = 0; i < maxMoves && !state.isOver; i++) {
    final move = bot.chooseMove(state)!;
    final (next, result) = engine.place(state, move.slot, move.row, move.col);
    for (final m in momentsOf(state, move, result)) {
      first.putIfAbsent(m, () => i);
    }
    state = next;
  }
  return first;
}
