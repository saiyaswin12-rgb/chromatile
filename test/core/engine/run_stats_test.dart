import 'package:chromatile/core/core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'engine_test_helpers.dart';

void main() {
  group('RunStats (§6.4 results stats)', () {
    test('counts lines, 7/8 near-misses and the best streak', () {
      // Row 7: 6 ember + 1 tide; an ember mono completes it at purity 7.
      final s = stateOf(
        '''
          ........
          ........
          ........
          ........
          ........
          ........
          ........
          RRRRRRT.
        ''',
        left: piece(PieceShape.mono, ChromaColor.ember),
        middle: piece(PieceShape.o2, ChromaColor.tide),
      );
      final (_, result) = play(s, 7, 7);
      final stats = const RunStats().add(result);
      expect(stats.placements, 1);
      expect(stats.lines, 1);
      expect(stats.prismLines, 0);
      expect(stats.nearMisses, 1);
      expect(stats.bestStreak, result.eventsOf<StreakChanged>().single.to);
      expect(stats.bestStreak, greaterThanOrEqualTo(1));
    });

    test('a rejected move changes nothing; JSON round-trips', () {
      final s = stateOf(
        'R.......${'........' * 7}',
        left: piece(PieceShape.mono, ChromaColor.ember),
      );
      final (_, rejected) = play(s, 0, 0);
      expect(rejected.accepted, isFalse);
      const stats = RunStats(lines: 3, bestStreak: 2);
      expect(stats.add(rejected), same(stats));
      expect(RunStats.fromJson(stats.toJson()), stats);
    });
  });
}
