import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/bot/bot_player.dart';
import '../../core/engine/game_state.dart';
import '../../game/chromatile_game.dart';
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
    this.script,
    super.key,
  });

  final int moves;
  final bool leftHanded;

  /// Runs once the game has loaded and laid out, before the capture (e.g.
  /// [dragScript]).
  final void Function(ChromatileGame game)? script;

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
          final game = ref.read(chromatileGameProvider);
          SceneHarness.holdReadyUntil(
            game.whenReady.then((_) => script?.call(game)),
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

/// When the scripted drag has settled on its anchor.
const Duration settledDragTime = Duration(milliseconds: 600);

/// Scene `drag_preview` (§9.1, S15): the bot's next (greedy) move dragged
/// from the tray toward its anchor, simulated in 1/120 s steps up to [t].
/// The pointer goes down at 0 ms, holds while the piece lifts, then
/// travels to the anchor between 60 and 380 ms (ease in-out) and stays:
/// from about 400 ms the ghost, the line preview and the lift shadow are
/// all settled. t = 0 (the plain `drag_preview` capture) means that settled
/// moment, 600 ms. Frozen scenes don't advance the drag by themselves.
void dragScript(ChromatileGame game, Duration t) {
  if (t == Duration.zero) t = settledDragTime;
  final state = game.state;
  final move = BotPlayer.greedy().chooseMove(state);
  final layout = game.layout;
  if (move == null || layout == null) return;
  final piece = state.tray[move.slot]!;
  final tray = layout.tray;
  final from = Offset(
    tray.left + tray.width / 6 * (2 * move.slot.index + 1),
    tray.center.dy,
  );
  final to = game.drag.touchForAnchor(piece.shape, move.row, move.col);
  final drag = game.drag..start(1, move.slot, from);
  const step = 1 / 120;
  final end = t.inMicroseconds / 1e6;
  for (var s = 0.0; s < end - 1e-9; s += step) {
    final k = ((s - 0.06) / 0.32).clamp(0.0, 1.0);
    drag
      ..move(1, Offset.lerp(from, to, Curves.easeInOut.transform(k))!)
      ..update(step);
  }
}
