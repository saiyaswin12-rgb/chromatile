// BotPlayer tests (S06 step 3, BUILD_PLAN P1.7, §8.4).
import 'dart:convert';

import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

import '../engine/engine_test_helpers.dart';

/// Row 7 holds 7 amber blocks; an amber mono at (7, 7) makes it a Prism
/// line. The tide block at (3, 3) keeps the board from going Pristine.
const String _almostRow = '''
  ........
  ........
  ........
  ...T....
  ........
  ........
  ........
  AAAAAAA.
''';

GameState _withTray(String ascii, List<Piece?> tray) =>
    GameState.start(board: board(ascii), tray: Tray(tray), seed: 1);

void main() {
  group('BotPlayer.greedy', () {
    test('takes the move with the best immediate score', () {
      final state = _withTray(_almostRow, [
        piece(PieceShape.mono, tide),
        piece(PieceShape.mono, amber),
        null,
      ]);
      final move = BotPlayer.greedy().chooseMove(state)!;
      // The amber mono completes a Prism line: 1 + 80 × 4 × 1.5 (streak 1)
      // = 481; the tide mono there would make a purity-7 line (241).
      expect((move.slot, move.row, move.col), (TraySlot.middle, 7, 7));
      expect(move.value, 481);
    });

    test('ties go to the first slot, then row-major position', () {
      final state = _withTray(emptyBoard, [
        piece(PieceShape.mono, tide),
        piece(PieceShape.mono, amber),
        piece(PieceShape.mono, ember),
      ]);
      final move = BotPlayer.greedy().chooseMove(state)!;
      expect((move.slot, move.row, move.col), (TraySlot.left, 0, 0));
      expect(move.value, 1);
    });

    test('a bigger piece wins on an empty board (placement points)', () {
      final state = _withTray(emptyBoard, [
        piece(PieceShape.mono, tide),
        null,
        piece(PieceShape.o3, amber),
      ]);
      final move = BotPlayer.greedy().chooseMove(state)!;
      expect((move.slot, move.row, move.col), (TraySlot.right, 0, 0));
    });

    test('an identical piece in a later slot is skipped', () {
      final state = _withTray(emptyBoard, [
        null,
        piece(PieceShape.dominoH, tide),
        piece(PieceShape.dominoH, tide),
      ]);
      expect(BotPlayer.greedy().chooseMove(state)!.slot, TraySlot.middle);
    });

    test('no move on a finished run or when nothing fits', () {
      final over = GameEngine().newGame(seed: 1).copyWith(isOver: true);
      expect(BotPlayer.greedy().chooseMove(over), isNull);
      final full = GameState.start(
        board: BoardState.fromCells(
          List.filled(GameConfig.cellCount, const Cell.stone()),
        ),
        tray: Tray([piece(PieceShape.mono, tide), null, null]),
        seed: 1,
      );
      expect(BotPlayer.greedy().chooseMove(full), isNull);
      expect(BotPlayer.heuristic().chooseMove(full), isNull);
    });
  });

  group('BotPlayer.heuristic features', () {
    test('empty cells and isolated holes', () {
      final state = _withTray(
        '''
        .A......
        A.......
        ........
        ........
        ........
        ......SS
        .....S.S
        ......S.
      ''',
        [null, null, null],
      );
      final f = BotPlayer.features(state, gained: 0);
      // (0,0) is walled by (0,1) and (1,0); (6,6) is walled on all sides;
      // (7,7) by (6,7) and (7,6).
      expect(f.holes, 3);
      expect(f.emptyCells, 64 - 7);
    });

    test('near-Gem windows (3 + 1 and 2 + 2), Gems, mixed windows', () {
      final state = _withTray(
        '''
        AA....aa
        A.....aa
        ........
        ........
        TT......
        ........
        AR......
        ........
      ''',
        [null, null, null],
      );
      final f = BotPlayer.features(state, gained: 0);
      expect(f.nearGem3, 1); // window (0,0)
      expect(f.nearGem2, 2); // windows (3,0) and (4,0); AR is mixed
      expect(f.gems, 1); // gem cells never count as near-Gem blocks
    });

    test('purity of near-complete lines: Σ (m − 4)² over 5–7 filled', () {
      final state = _withTray(
        '''
        RRRRRRA.
        ........
        RRRRR...
        ........
        RRRR....
        ........
        RRRRRRRR
        IIIIIRR.
      ''',
        [null, null, null],
      );
      // Row 0: 7 filled, m 6 → 4. Row 2: 5 filled, m 5 → 1. Row 4: only 4
      // filled. Row 6 is full (it would clear). Row 7: m 2 (ice has no
      // color). Columns have at most 5 filled with m ≤ 4.
      expect(BotPlayer.features(state, gained: 0).linePurity, 5);
    });

    test('T3 probe fit and dead tray pieces', () {
      expect(
        BotPlayer.features(
          _withTray(emptyBoard, [null, null, null]),
          gained: 0,
        ).probeFit,
        PieceShape.ofTier(PieceTier.t3).length,
      );
      final state = _withTray(
        '''
        SSSSSSSS
        SSSSSSSS
        SSSSSSSS
        SSSSSSSS
        SSSSSSSS
        SSSSSSSS
        SSSSSSSS
        ........
      ''',
        [piece(PieceShape.o3, tide), piece(PieceShape.mono, amber), null],
      );
      final f = BotPlayer.features(state, gained: 12);
      expect(f.probeFit, 1); // only i5H fits in one empty row
      expect(f.deadTrayPieces, 1); // the o3
      expect(f.score, 12);
    });

    test('valueFor is the weighted sum', () {
      const f = BotFeatures(
        score: 100,
        emptyCells: 40,
        holes: 2,
        probeFit: 5,
        deadTrayPieces: 1,
        gems: 1,
        nearGem3: 2,
        nearGem2: 3,
        linePurity: 4,
      );
      const w = BotWeights();
      expect(
        f.valueFor(w),
        100 * w.score +
            40 * w.emptyCells +
            2 * w.holes +
            5 * w.probeFit +
            w.deadTrayPieces +
            w.gems +
            2 * w.nearGem3 +
            3 * w.nearGem2 +
            4 * w.linePurity,
      );
    });

    test('takes an obvious line clear', () {
      final state = _withTray(_almostRow, [
        piece(PieceShape.mono, amber),
        null,
        null,
      ]);
      final move = BotPlayer.heuristic().chooseMove(state)!;
      expect((move.row, move.col), (7, 7));
    });
  });

  group('BotWeights', () {
    test('the color weights are exactly the color features', () {
      // Every weight non-zero, so withoutColor must change exactly the
      // color ones.
      const w = BotWeights(nearGem2: 5);
      expect(const BotWeights().usesColor, isTrue);
      final off = w.withoutColor().toJson();
      final on = w.toJson();
      expect(BotWeights.colorWeightNames.toSet(), {
        'gems',
        'nearGem3',
        'nearGem2',
        'linePurity',
      });
      for (final name in on.keys) {
        if (BotWeights.colorWeightNames.contains(name)) {
          expect(on[name], isNot(0), reason: name);
          expect(off[name], 0, reason: name);
        } else {
          expect(off[name], on[name], reason: name);
        }
      }
      expect(w.usesColor, isTrue);
      expect(w.withoutColor().usesColor, isFalse);
    });

    test('fromJson overrides named weights and keeps the rest', () {
      final w = BotWeights.fromJson({'holes': -7, 'gems': 0.5});
      expect((w.holes, w.gems), (-7.0, 0.5));
      expect(w.emptyCells, const BotWeights().emptyCells);
      expect(BotWeights.fromJson(w.toJson()).toJson(), w.toJson());
    });

    test('color-blind bot ignores color-only differences', () {
      // Same shapes, different colors: with color weights at 0 the two
      // boards evaluate the same, with them on they don't.
      const ascii1 = '''
        AA......
        A.......
        ........
        ........
        ........
        ........
        ........
        ........
      ''';
      const ascii2 = '''
        AR......
        A.......
        ........
        ........
        ........
        ........
        ........
        ........
      ''';
      final f1 = BotPlayer.features(
        _withTray(ascii1, [null, null, null]),
        gained: 3,
      );
      final f2 = BotPlayer.features(
        _withTray(ascii2, [null, null, null]),
        gained: 3,
      );
      const w = BotWeights();
      expect(f1.valueFor(w.withoutColor()), f2.valueFor(w.withoutColor()));
      expect(f1.valueFor(w), greaterThan(f2.valueFor(w)));
    });
  });

  group('BotPlayer.play', () {
    for (final kind in BotKind.values) {
      BotPlayer bot() =>
          kind == BotKind.greedy ? BotPlayer.greedy() : BotPlayer.heuristic();

      test('${kind.name}: plays legal moves until game over', () {
        final player = bot();
        final run = player.play(seed: 3);
        expect(run.last.isOver, isTrue);
        expect(run.placements, greaterThan(0));
        expect(run.last.turn, run.placements);
        for (final t in run.turns) {
          expect(t.result.accepted, isTrue);
        }
        expect(run.turns.last.result.events.last, isA<GameOver>());
        expect(player.engine.canUndo, isFalse);
      });

      test('${kind.name}: same seed gives the same event log', () {
        final a = bot().play(seed: 17);
        final b = bot().play(seed: 17);
        expect(b.eventLog, a.eventLog);
        expect(b.eventLogHash, a.eventLogHash);
        expect(b.last, a.last);
        expect(bot().play(seed: 18).eventLog, isNot(a.eventLog));
      });
    }

    test('maxTurns stops a run early and keepStates records states', () {
      final run = BotPlayer.heuristic().play(
        seed: 2,
        maxTurns: 5,
        keepStates: true,
      );
      expect(run.placements, 5);
      expect(run.turns.last.after, run.last);
      expect(BotPlayer.heuristic().play(seed: 2).turns.first.after, isNull);
    });

    test('replaying the recorded moves reproduces every event (§8.4)', () {
      final run = BotPlayer.heuristic().play(seed: 8);
      final engine = GameEngine();
      var state = run.initial;
      for (final t in run.turns) {
        final (next, result) = engine.place(
          state,
          t.move.slot,
          t.move.row,
          t.move.col,
        );
        expect(result.toJson(), t.result.toJson());
        state = next;
      }
      expect(state, run.last);
    });

    test('a JSON save mid-run resumes the exact same game', () {
      final run = BotPlayer.heuristic().play(seed: 4, keepStates: true);
      expect(run.placements, greaterThan(12));
      final saved = jsonEncode(run.turns[9].after!.toJson());
      final resumed = GameState.fromJson(
        jsonDecode(saved) as Map<String, Object?>,
      );
      final bot = BotPlayer.heuristic();
      var state = resumed;
      for (final t in run.turns.skip(10)) {
        final move = bot.chooseMove(state)!;
        expect(
          (move.slot, move.row, move.col),
          (t.move.slot, t.move.row, t.move.col),
        );
        final (next, result) = bot.engine.place(
          state,
          move.slot,
          move.row,
          move.col,
        );
        expect(result.toJson(), t.result.toJson());
        state = next;
      }
      expect(state, run.last);
    });

    test('a Journey preset board is played from', () {
      final preset = board(_almostRow);
      final run = BotPlayer.greedy().play(
        seed: 6,
        board: preset,
        mode: GameMode.journey,
      );
      expect(run.initial.board, preset);
      expect(run.last.mode, GameMode.journey);
    });
  });

  group('Event log hashing', () {
    test('FNV-1a 32-bit test vectors', () {
      expect(BotRun.fnv1a32(''), '811c9dc5');
      expect(BotRun.fnv1a32('a'), 'e40c292c');
      expect(BotRun.fnv1a32('foobar'), 'bf9cf968');
      expect(BotRun.fnv1a32('Prism ×2'), hasLength(8));
    });

    test('canonical JSON writes whole-number doubles as ints', () {
      expect(
        BotRun.canonicalJson({
          'a': 1.0,
          'b': [80.0, 1.5, 2],
          'c': {'d': 0.0, 'e': 'x', 'f': null, 'g': true},
        }),
        {
          'a': 1,
          'b': [80, 1.5, 2],
          'c': {'d': 0, 'e': 'x', 'f': null, 'g': true},
        },
      );
      final log = BotPlayer.heuristic().play(seed: 2).eventLog;
      expect(log.contains(RegExp(r'\d\.0[,}\]]')), isFalse);
    });
  });
}
