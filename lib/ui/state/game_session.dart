import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/engine/game_state.dart';
import '../../game/chromatile_game.dart';
import '../../services/audio/audio_service.dart';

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

/// The app's `SharedPreferences`, loaded before the app starts (`main`).
/// Null in scenes and tests, where the best score stays in memory.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// The best Classic score, kept in `shared_preferences` (S17; it moves into
/// `SaveData` in S31).
class BestScoreNotifier extends Notifier<int> {
  /// The preferences key.
  static const String key = 'best_classic';

  @override
  int build() => ref.watch(sharedPreferencesProvider)?.getInt(key) ?? 0;

  /// Raises the best to [score] if it is higher, and stores it.
  void submit(int score) {
    if (score <= state) return;
    state = score;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) unawaited(prefs.setInt(key, score));
  }
}

final bestScoreProvider = NotifierProvider<BestScoreNotifier, int>(
  BestScoreNotifier.new,
);

/// The game's sound. Silent unless the app provides the platform's service
/// (`main`), so scenes and tests never play anything.
final audioServiceProvider = Provider<AudioService>(
  (ref) => AudioService.silent(),
);

/// The session's Flame game.
final chromatileGameProvider = Provider<ChromatileGame>(
  (ref) => ChromatileGame(
    seed: ref.watch(gameSeedProvider),
    best: ref.read(bestScoreProvider),
    initial: ref.watch(gameInitialStateProvider),
    audio: ref.watch(audioServiceProvider),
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
