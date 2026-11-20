// Frame timing while the game plays (S18 step 4, BUILD_PLAN §4.9):
//
//   flutter drive --profile --driver=test_driver/perf_driver.dart
//     --target=integration_test/perf_test.dart -d emulator-5554
//
// The heuristic bot's runs are planned before tracing (its search runs on
// the UI thread and would otherwise count as frame cost); the traced action
// then plays a move every 450 ms for 30 s on the live game screen: line
// clears, floating text, NEW BEST, game over and Replay included. The
// driver writes build/play_timeline.timeline_summary.json.
import 'package:chromatile/debug/scene_harness.dart';
import 'package:chromatile/debug/scenes/play_bench.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'harness.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('frame times while the bot plays', (tester) async {
    const seed = SceneHarness.seed;
    final plans = [for (var i = 0; i < 4; i++) plannedRun(seed + i)];
    final game = await pumpClassic(tester, seed);
    await runFor(tester, const Duration(seconds: 2)); // warm-up
    var moves = 0;
    var clears = 0;
    await binding.traceAction(() async {
      final watch = Stopwatch()..start();
      var run = 0;
      var step = 0;
      while (watch.elapsed < const Duration(seconds: 30)) {
        if (game.state.isOver) {
          await runFor(tester, const Duration(milliseconds: 3500));
          game.restart();
          run++;
          step = 0;
          continue;
        }
        final plan = plans[run % plans.length];
        if (step >= plan.length) break;
        final m = plan[step++];
        final result = game.place(m.slot, m.row, m.col);
        moves++;
        if (result.linesCleared > 0) clears++;
        await runFor(tester, const Duration(milliseconds: 450));
      }
    }, reportKey: 'play_timeline');
    binding.reportData!['play_stats'] = {
      'moves': moves,
      'clears': clears,
      'peak_particles': game.particles.peak,
    };
  });
}
