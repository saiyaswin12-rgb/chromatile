// Phase 4 automated play-test (S24 step 5, BUILD_PLAN §0.6): the S18
// play-test extended to the Color Alchemy mechanics. The heuristic bot
// plays 20 seeded Classic runs whose first [dragsPerRun] moves (played by
// REAL drag gestures) contain a Prism Clear, a Gem Burst chain (depth ≥ 2),
// a Prism Piece and a streak of 4 or more (`tool/playtest_seeds.dart`
// picked the seeds; `p4_scenarios.dart`).
//
//   flutter build apk --profile -t integration_test/playtest_p4_test.dart
//   flutter drive --profile --driver=test_driver/integration_test.dart \
//     --target=integration_test/playtest_p4_test.dart \
//     --use-application-binary=<apk> -d emulator-5554
//
// The S18 assertions, per run: every drag snaps onto the bot's target and
// lands exactly there (the state equals the headless engine's), the final
// state equals a headless replay, no exceptions, game over → results card
// → a real tap on Replay. New: every moment happens during a real drag and
// the game plays its effect (Prism hitstop and PRISM text, chain waves at
// depth ≥ 2, the Prism Piece's arrival and recolor wave, the ember rim
// fire); frame times are recorded for the whole test.
import 'dart:ui' show FrameTiming;

import 'package:chromatile/core/core.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/drag_controller.dart';
import 'package:chromatile/ui/hud/results_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'harness.dart';
import 'p4_scenarios.dart';

/// `dart run tool/playtest_seeds.dart 2400 20 45` (S24, tier table c4).
const List<int> seeds = [
  2409, 2436, 2456, 2467, 2469, 2499, 2540, 2557, 2584, 2619, //
  2667, 2670, 2770, 2774, 2792, 2840, 2859, 2896, 2925, 2929,
];

/// Real drags per run: every seed shows all four moments by move 44.
const int dragsPerRun = 45;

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
      // A drop during a chain's hitstop is held until it ends (§8.4).
      timeout: const Duration(seconds: 8),
    );
  }

  /// Checks that the move just dropped played the effect of each moment.
  Future<void> expectEffects(
    WidgetTester tester,
    ChromatileGame game,
    Set<P4Moment> moments,
    String where,
  ) async {
    final t = game.lastTimeline!;
    for (final m in moments) {
      switch (m) {
        case P4Moment.prismClear:
          expect(t.hitstops, isNotEmpty, reason: '$where: Prism hitstop');
          expect(t.prismTexts, isNotEmpty, reason: '$where: PRISM text');
        case P4Moment.gemChain:
          expect(
            t.bursts.where((b) => b.depth >= 2),
            isNotEmpty,
            reason: '$where: a chain wave at depth ≥ 2',
          );
        case P4Moment.prismPiece:
          expect(t.recolor, isNotNull, reason: '$where: recolor wave');
        case P4Moment.streak4:
          expect(t.streak?.to, greaterThanOrEqualTo(4), reason: where);
          await waitFor(
            tester,
            () => game.streak.look.fire > 0,
            reason: '$where: the ember rim fire',
            timeout: const Duration(seconds: 4),
          );
      }
    }
    // Let the moment play out on screen (frames are being recorded).
    await runFor(tester, const Duration(milliseconds: 1500));
  }

  testWidgets('20 seeded Phase 4 runs through real drag gestures', (
    tester,
  ) async {
    final frames = <FrameTiming>[];
    void onTimings(List<FrameTiming> t) => frames.addAll(t);
    WidgetsBinding.instance.addTimingsCallback(onTimings);

    final game = await pumpClassic(tester, seeds.first);
    final engine = GameEngine();
    final bot = BotPlayer.heuristic();
    final seen = {for (final m in P4Moment.values) m: 0};
    var arrivals = 0;
    var totalDrags = 0;
    var totalMoves = 0;
    for (var run = 0; run < seeds.length; run++) {
      final seed = seeds[run];
      final start = game.state;
      expect(start, engine.newGame(seed: seed, best: start.best));
      final moves = <BotMove>[];
      final runMoments = <P4Moment>{};
      final runFrom = frames.length;
      while (!game.state.isOver) {
        final before = game.state;
        final move = bot.chooseMove(before);
        expect(move, isNotNull, reason: 'run $run: a move while not over');
        final where = 'run $run (seed $seed) move ${moves.length}';
        if (moves.length < dragsPerRun) {
          await dragMove(tester, game, move!, where);
          totalDrags++;
          final (expected, result) = engine.place(
            before,
            move.slot,
            move.row,
            move.col,
          );
          expect(game.state, expected, reason: '$where: landed on target');
          final moments = momentsOf(before, move, result);
          final dealtPrism =
              !before.tray.pieces.any((p) => p.isPrism) &&
              expected.tray.pieces.any((p) => p.isPrism);
          if (dealtPrism) {
            expect(
              game.lastTimeline!.arrivals,
              isNotEmpty,
              reason: '$where: Prism Piece arrival',
            );
            arrivals++;
          }
          if (moments.isNotEmpty) {
            await expectEffects(tester, game, moments, where);
            runMoments.addAll(moments);
            for (final m in moments) {
              seen[m] = seen[m]! + 1;
            }
          }
        } else {
          expect(game.place(move!.slot, move.row, move.col).accepted, isTrue);
          await tester.pump(const Duration(milliseconds: 16));
        }
        moves.add(move);
      }
      expect(
        runMoments,
        P4Moment.values.toSet(),
        reason: 'run $run (seed $seed): every moment by real drag',
      );
      var replay = engine.newGame(seed: seed, best: start.best);
      for (final m in moves) {
        (replay, _) = engine.place(replay, m.slot, m.row, m.col);
      }
      expect(game.state, replay, reason: 'run $run: headless replay');
      totalMoves += moves.length;
      final lines = game.stats.lines;
      final streak = game.stats.bestStreak;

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
      expect(game.state, engine.newGame(seed: seed + 1, best: game.state.best));
      expect(tester.takeException(), isNull);
      if (run + 1 < seeds.length) game.restart(seed: seeds[run + 1]);
      await tester.pump(const Duration(milliseconds: 16));

      final runFrames = frames.sublist(runFrom);
      final worst = runFrames.isEmpty
          ? 0
          : runFrames
                .map((f) => f.totalSpan.inMicroseconds)
                .reduce((a, b) => a > b ? a : b);
      // ignore: avoid_print
      print(
        'PLAYTEST4 run $run seed $seed: ${moves.length} placements '
        '($dragsPerRun by drag), score ${replay.score}, lines $lines, '
        'best streak $streak, worst frame ${(worst / 1000).toStringAsFixed(1)} ms',
      );
    }
    WidgetsBinding.instance.removeTimingsCallback(onTimings);

    final spans = [for (final f in frames) f.totalSpan.inMicroseconds]..sort();
    final builds = [for (final f in frames) f.buildDuration.inMicroseconds]
      ..sort();
    final rasters = [for (final f in frames) f.rasterDuration.inMicroseconds]
      ..sort();
    String ms(int us) => (us / 1000).toStringAsFixed(1);
    String pct(List<int> v, double p) => ms(v[((v.length - 1) * p).round()]);
    // ignore: avoid_print
    print(
      'PLAYTEST4 done: ${seeds.length} runs, $totalMoves placements, '
      '$totalDrags drags, moments ${seen.map((k, v) => MapEntry(k.name, v))}, '
      'Prism arrivals $arrivals, peak particles ${game.particles.peak}',
    );
    // ignore: avoid_print
    print(
      'PLAYTEST4 frames ${spans.length}: total p50 ${pct(spans, 0.5)} '
      'p95 ${pct(spans, 0.95)} p99 ${pct(spans, 0.99)} '
      'worst ${ms(spans.last)} ms; build p95 ${pct(builds, 0.95)}; '
      'raster p95 ${pct(rasters, 0.95)}; '
      'over 16.6 ms ${spans.where((s) => s > 16667).length}, '
      'over 33 ms ${spans.where((s) => s > 33333).length}',
    );
  }, timeout: const Timeout(Duration(minutes: 90)));
}
