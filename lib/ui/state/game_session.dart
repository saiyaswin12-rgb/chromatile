import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/game_state.dart';
import '../../game/chromatile_game.dart';

/// The seed of the session's first run. Scenes and tests override it.
final gameSeedProvider = Provider<int>(
  (ref) => DateTime.now().microsecondsSinceEpoch & 0x7fffffff,
  dependencies: const [],
);

/// A state to start the session from instead of a fresh run (scenes,
/// and S31's resume).
final gameInitialStateProvider = Provider<GameState?>(
  (ref) => null,
  dependencies: const [],
);

/// The best Classic score. In memory for now: `shared_preferences` in S17,
/// `SaveData` in S31.
class BestScoreNotifier extends Notifier<int> {
  @override
  int build() => 0;

  /// Raises the best to [score] if it is higher.
  void submit(int score) {
    if (score > state) state = score;
  }
}

final bestScoreProvider = NotifierProvider<BestScoreNotifier, int>(
  BestScoreNotifier.new,
);

/// The session's Flame game.
final chromatileGameProvider = Provider<ChromatileGame>(
  (ref) => ChromatileGame(
    seed: ref.watch(gameSeedProvider),
    best: ref.read(bestScoreProvider),
    initial: ref.watch(gameInitialStateProvider),
  ),
  // Scopes (scenes, tests) may override the seed and start state.
  dependencies: [gameSeedProvider, gameInitialStateProvider],
);

/// The game session's current [GameState], following the game's moves and
/// restarts; it also feeds the best score.
class GameSessionNotifier extends Notifier<GameState> {
  @override
  GameState build() {
    final game = ref.watch(chromatileGameProvider);
    final StreamSubscription<GameState> sub = game.states.listen((s) {
      state = s;
      ref.read(bestScoreProvider.notifier).submit(s.best);
    });
    ref.onDispose(sub.cancel);
    return game.state;
  }
}

final gameSessionProvider = NotifierProvider<GameSessionNotifier, GameState>(
  GameSessionNotifier.new,
  dependencies: [chromatileGameProvider],
);
