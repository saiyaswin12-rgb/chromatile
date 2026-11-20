import 'package:chromatile/core/core.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/game_over_sequence.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter_test/flutter_test.dart';

import '../core/engine/engine_test_helpers.dart';

Duration ms(int v) => Duration(milliseconds: v);

void main() {
  group('GameOverSequence (§4.6)', () {
    void run(GameOverSequence s, int millis) {
      for (var i = 0; i < millis; i++) {
        s.update(0.001);
      }
    }

    test('rows fall bottom-up 40 ms apart after the 600 ms desaturation', () {
      expect(GameOverSequence.fallStart(7, 0), ms(600));
      expect(GameOverSequence.fallStart(6, 0), ms(640));
      expect(GameOverSequence.fallStart(0, 0), ms(600 + 7 * 40));
      // One by one along a row, never overlapping the next row.
      expect(GameOverSequence.fallStart(7, 7), ms(600 + 7 * 5));
      expect(
        GameOverSequence.fallStart(7, 7),
        lessThan(GameOverSequence.fallStart(6, 0)),
      );
    });

    test('beat, desaturation, falling, then the results card', () {
      final b = board('''
        R.......
        ........
        ........
        ........
        ........
        ........
        ........
        TA......
      ''');
      final s = GameOverSequence()..start(b, delay: Motion.drop);
      expect(s.active, isTrue);
      expect(s.time, -(Motion.drop + GameOverSequence.beat));
      expect(s.saturation, 1);
      run(s, 370); // the landing and the beat
      expect(s.time, Duration.zero);
      expect(s.saturation, 1);
      run(s, 300);
      expect(s.saturation, closeTo(0.5, 0.01));
      expect(s.remaining(b), b, reason: 'nothing falls while greying');
      run(s, 310); // 610 ms: grey; row 7 (600 and 605 ms) has started
      expect(s.saturation, 0);
      final r = s.remaining(b);
      expect(r.cellAt(7, 0).isEmpty, isTrue);
      expect(r.cellAt(7, 1).isEmpty, isTrue);
      expect(r.cellAt(0, 0).isEmpty, isFalse);
      expect(s.resultsShown, isFalse);
      // Row 0 starts at 880 ms; the card 380 ms later.
      expect(s.resultsAt, ms(600 + 7 * 40 + 380));
      run(s, 670); // 1,280 ms
      expect(s.remaining(b).isEmpty, isTrue);
      expect(s.resultsShown, isTrue);
      expect(s.cardRise, lessThan(0.2));
      run(s, 1500);
      expect(s.cardRise, closeTo(1, 0.02));
      expect(s.resultsScore(5288), 5288);
      s.reset();
      expect(s.active, isFalse);
      expect(s.saturation, 1);
    });
  });

  group('danger state (§4.5)', () {
    test('fewer than 2 tray pieces fit (or the last one does not)', () {
      const crowded = '''
        RRAV.TOO
        T.RRAV.O
        OOT...AV
        VAR.TT.R
        .ROOAV..
        AVT.RR.O
        TT.OAVVA
        ROAV.TRR
      ''';
      GameState withTray(List<Piece?> slots) =>
          GameState.start(board: board(crowded), tray: Tray(slots), seed: 1);
      final o3 = piece(PieceShape.o3, ChromaColor.orchid);
      final i5 = piece(PieceShape.i5H, ChromaColor.amber);
      final i3 = piece(PieceShape.i3H, ChromaColor.tide);
      final mono = piece(PieceShape.mono, ChromaColor.verdant);
      expect(ChromatileGame.isDanger(withTray([o3, i5, i3])), isTrue);
      expect(ChromatileGame.isDanger(withTray([o3, mono, i3])), isFalse);
      // A single piece left that fits is not danger; one that doesn't is.
      expect(ChromatileGame.isDanger(withTray([null, null, i3])), isFalse);
      expect(ChromatileGame.isDanger(withTray([null, o3, null])), isTrue);
      // An empty board is never in danger.
      expect(
        ChromatileGame.isDanger(
          GameState.start(tray: Tray([o3, i5, i3]), seed: 1),
        ),
        isFalse,
      );
    });
  });
}
