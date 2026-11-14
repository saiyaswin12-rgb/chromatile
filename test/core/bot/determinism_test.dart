// Determinism test (S06 step 5, BUILD_PLAN P1.9, §8.4): 100 seeded
// heuristic-bot games, each event log hashed and compared with the hashes
// recorded on the first run. The same games are checked under dart2js by
// tool/determinism_web_check.dart.
import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

import 'determinism_hashes.dart';

void main() {
  test(
    '100 seeded heuristic-bot games match the recorded event-log hashes',
    () {
      expect(determinismHashes, hasLength(determinismGames));
      final got = <String>[];
      var placements = 0;
      for (var i = 0; i < determinismGames; i++) {
        final run = BotPlayer.heuristic().play(seed: determinismSeed(i));
        expect(run.last.isOver, isTrue, reason: 'seed ${determinismSeed(i)}');
        placements += run.placements;
        got.add(run.eventLogHash);
      }
      // Compare all at once so a mismatch lists every changed game.
      expect(got, determinismHashes);
      // The games are real games, not trivial ones.
      expect(placements, greaterThan(determinismGames * 20));
      expect(got.toSet(), hasLength(determinismGames));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  test('the same seed and moves give the same event log twice in a row', () {
    for (final i in [0, 1, 2, 50]) {
      final seed = determinismSeed(i);
      final a = BotPlayer.heuristic().play(seed: seed);
      final b = BotPlayer.heuristic().play(seed: seed);
      expect(b.eventLog, a.eventLog);
    }
  });
}
