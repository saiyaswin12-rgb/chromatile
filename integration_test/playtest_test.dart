// Automated play-test (S18 step 3, BUILD_PLAN §0.6): the heuristic bot
// plays 20 seeded Classic runs through REAL drag gestures (pointer down on
// the tray slot, a path of moves to the target, up) on a device.
//
//   flutter test integration_test/playtest_test.dart -d emulator-5554
//
// Each run: up to [dragsPerRun] placements by drag, each checked to land
// exactly on the bot's target (the state equals the headless engine's);
// the rest of the run is played directly, so every run reaches game over,
// the game-over sequence and a real tap on Replay. Every run's final state
// must equal a headless replay of its moves from the same seed.
import 'package:chromatile/core/core.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/drag_controller.dart';
import 'package:chromatile/ui/hud/results_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'harness.dart';

const int baseSeed = 1800;
const int runs = 20;

/// Real drags per run (D048): the emulator on this laptop takes about a
/// second per gesture, so 20 full runs (~90 placements each) would take
/// about an hour.
const int dragsPerRun = 30;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  Future<void> dragMove(
    WidgetTester tester,
    ChromatileGame game,
    BotMove move,
    String where,
  ) async {
    final l = game.layout!;
    final shape = game.state.tray[move.slot]!.shape;
    final from = Offset(
      l.tray.left + l.tray.width / 6 * (2 * move.slot.index + 1),
      l.tray.center.dy,
    );
    final to = game.drag.touchForAnchor(shape, move.row, move.col);
    final turn = game.state.turn;
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 16));
    const steps = 12;
    for (var i = 1; i <= steps; i++) {
      // A slight bow, like a thumb.
      final u = i / steps;
      final p = Offset.lerp(from, to, u)!;
      await gesture.moveTo(p + Offset(u * (1 - u) * 40, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await waitFor(
      tester,
      () => game.drag.anchor == (move.row, move.col),
      reason: '$where: snap onto (${move.row}, ${move.col})',
    );
    await gesture.up();
    await waitFor(
      tester,
      () => game.state.turn == turn + 1 && game.drag.phase == DragPhase.idle,
      reason: '$where: the drop to land',
    );
  }

  testWidgets(
    '20 seeded Classic runs through real drag gestures',
    (tester) async {
      final game = await pumpClassic(tester, baseSeed);
      final engine = GameEngine();
      final bot = BotPlayer.heuristic();
      var totalDrags = 0;
      var totalMoves = 0;
      for (var run = 0; run < runs; run++) {
        final seed = baseSeed + run;
        final start = game.state;
        expect(start, engine.newGame(seed: seed, best: start.best));
        final moves = <BotMove>[];
        while (!game.state.isOver) {
          final before = game.state;
          final move = bot.chooseMove(before);
          expect(move, isNotNull, reason: 'run $run: a move while not over');
          final where = 'run $run move ${moves.length}';
          if (moves.length < dragsPerRun) {
            await dragMove(tester, game, move!, where);
            totalDrags++;
            final (expected, _) = engine.place(
              before,
              move.slot,
              move.row,
              move.col,
            );
            expect(game.state, expected, reason: '$where: landed on target');
          } else {
            expect(
              game.place(move!.slot, move.row, move.col).accepted,
              isTrue,
            );
            await tester.pump(const Duration(milliseconds: 16));
          }
          moves.add(move);
        }
        // The same moves, headless, from the same seed.
        var replay = engine.newGame(seed: seed, best: start.best);
        for (final m in moves) {
          (replay, _) = engine.place(replay, m.slot, m.row, m.col);
        }
        expect(game.state, replay, reason: 'run $run: headless replay');
        totalMoves += moves.length;
        final lines = game.stats.lines;

        // Game over → the results card → Replay (a real tap).
        await waitFor(
          tester,
          () =>
              find.byType(ResultsCard).evaluate().isNotEmpty &&
              game.gameOver.cardRise > 0.95,
          reason: 'run $run: the results card',
          timeout: const Duration(seconds: 15),
        );
        await tester.tap(find.text('Replay'));
        await tester.pump(const Duration(milliseconds: 16));
        expect(game.state.turn, 0, reason: 'run $run: Replay starts a run');
        expect(tester.takeException(), isNull);
        final drags = moves.length < dragsPerRun ? moves.length : dragsPerRun;
        // ignore: avoid_print
        print(
          'PLAYTEST run $run seed $seed: ${moves.length} placements '
          '($drags by drag), score ${replay.score}, lines $lines',
        );
      }
      // ignore: avoid_print
      print(
        'PLAYTEST done: $runs runs, $totalMoves placements, '
        '$totalDrags drags, peak particles ${game.particles.peak}',
      );
    },
    timeout: const Timeout(Duration(minutes: 90)),
  );
}
