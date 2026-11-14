import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/bot/bot_player.dart';
import '../../core/engine/game_state.dart';
import '../../ui/screens/game_screen.dart';
import '../../ui/state/game_session.dart';
import '../../ui/state/settings.dart';
import '../scene_harness.dart';

/// Scene `game_screen_layout` (S14): the real game screen (Flame game +
/// HUD overlay) on a run the heuristic bot has played [moves] moves into,
/// from the harness seed (18: a fresh 3-piece deal), so the board and tray
/// show a real mid-game.
/// With [leftHanded] (scene `game_screen_left_handed`) the HUD is mirrored.
class GameScreenLayoutScene extends StatelessWidget {
  const GameScreenLayoutScene({
    this.moves = 18,
    this.leftHanded = false,
    super.key,
  });

  final int moves;
  final bool leftHanded;

  /// The run after [moves] heuristic-bot moves from [seed].
  static GameState botRun(int seed, int moves) {
    final bot = BotPlayer.heuristic();
    var state = bot.engine.newGame(seed: seed);
    for (var i = 0; i < moves && !state.isOver; i++) {
      final move = bot.chooseMove(state);
      if (move == null) break;
      (state, _) = bot.engine.place(state, move.slot, move.row, move.col);
    }
    return state;
  }

  @override
  Widget build(BuildContext context) {
    final initial = botRun(SceneHarness.seed, moves);
    return ProviderScope(
      overrides: [
        gameSeedProvider.overrideWithValue(SceneHarness.seed),
        gameInitialStateProvider.overrideWithValue(initial),
        if (leftHanded) settingsProvider.overrideWith(_LeftHanded.new),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          SceneHarness.holdReadyUntil(
            ref.read(chromatileGameProvider).whenReady,
          );
          return const GameScreen();
        },
      ),
    );
  }
}

class _LeftHanded extends SettingsNotifier {
  @override
  Settings build() => const Settings(leftHanded: true);
}
