// S05: GameEngine steps 3 and 8–12 (§2.4) and Undo (§2.10).
import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

import 'engine_test_helpers.dart';

/// Row i empty at columns i and i + 4 (mod 8): every row and column keeps 2
/// non-adjacent empty cells, so no line is full and no domino fits.
const String _noDominoBoard = '''
.RRR.RRR
R.RRR.RR
RR.RRR.R
RRR.RRR.
.RRR.RRR
R.RRR.RR
RR.RRR.R
RRR.RRR.''';

/// Rows 0–2 one cell short at column 7: row 0 becomes a Prism line, rows 1
/// and 2 purity 7, and the tide gem at (2,2) bursts. All three meter
/// sources fire in one turn.
const String _threeSourceBoard = '''
RRRRRRR.
AAAAAAA.
TTttTTT.
..tt....
........
........
........
........''';

void main() {
  group('§2.4 step 3 — Prism recolor (§2.6)', () {
    test('the Prism Piece takes the row majority and recolors the row', () {
      final s = stateOf(
        '''
        RRRAA.TT
        ........
        ........
        ........
        ........
        ........
        ........
        ........''',
        left: const Piece.prism(),
        middle: piece(PieceShape.mono, tide),
      );
      final (next, result) = play(s, 0, 5);
      final placed = result.eventsOf<Placed>().single;
      expect(placed.color, ember);
      final recolored = result.eventsOf<Recolored>().single;
      expect(recolored.row, 0);
      expect(recolored.color, ember);
      expect(recolored.cells, [(0, 3), (0, 4), (0, 6), (0, 7)]);
      expect(types(result).take(3), ['placed', 'recolored', 'linesCleared']);

      // The full row is now a Prism line, and the board is Pristine.
      final line = result.lines.single;
      expect(line.isPrism, isTrue);
      expect(line.dominantColor, ember);
      expect(next.board.isEmpty, isTrue);
      // 1 + (80 × 4 + 1000) × 1.5 (streak 0 → 1).
      expect(result.points, 1981);
      expect(next.meter, 1);
    });

    test('a tie takes the earlier color in enum order', () {
      final s = stateOf(
        'AATT....${'.' * 56}',
        left: const Piece.prism(),
        middle: piece(PieceShape.mono, tide),
      );
      final (next, result) = play(s, 0, 4);
      expect(result.eventsOf<Recolored>().single.color, amber);
      expect(next.board.toAscii().split('\n').first, 'AAAAA...');
    });

    test('gems keep their color and still count for the majority', () {
      final s = stateOf(
        '''
        ttRR.A..
        tt......
        ${'.' * 48}''',
        left: const Piece.prism(),
        middle: piece(PieceShape.mono, tide),
      );
      final (next, result) = play(s, 0, 4);
      // tide 2 (gem) vs ember 2: tie → ember (enum order).
      final recolored = result.eventsOf<Recolored>().single;
      expect(recolored.color, ember);
      expect(recolored.cells, [(0, 5)]);
      expect(next.board.toAscii().split('\n').first, 'ttRRRR..');
    });

    test('an empty row makes it ember and recolors nothing', () {
      final s = stateOf(
        emptyBoard,
        left: const Piece.prism(),
        middle: piece(PieceShape.mono, tide),
        turn: 4,
      );
      final (next, result) = play(s, 3, 3);
      final recolored = result.eventsOf<Recolored>().single;
      expect(recolored.color, ember);
      expect(recolored.cells, isEmpty);
      expect(next.board.cellAt(3, 3), const Cell.block(ember, placementId: 5));
    });

    test('the recolor feeds Gem Fusion in step 4', () {
      // Row 0 becomes tide; the tide cells at (0,0)–(1,1) then fuse.
      final s = stateOf(
        '''
        ATTT....
        TT......
        ${'.' * 48}''',
        left: const Piece.prism(),
        middle: piece(PieceShape.mono, tide),
        placements: '''
        12......
        33......
        ${'.' * 48}''',
        turn: 3,
      );
      final (next, result) = play(s, 0, 4);
      expect(types(result).take(3), ['placed', 'recolored', 'fused']);
      expect(next.board.cellAt(0, 0).kind, CellKind.gem);
    });
  });

  group('§2.4 steps 8–10 — score, streak, meter', () {
    test('all three meter sources in one turn fill the meter', () {
      final s = stateOf(
        _threeSourceBoard,
        left: piece(PieceShape.i3V, ember),
        middle: piece(PieceShape.mono, verdant),
      );
      final (next, result) = play(s, 0, 7);
      expect(types(result), [
        'placed',
        'linesCleared',
        'gemBurst',
        'scored',
        'streakChanged',
        'meterChanged',
      ]);
      expect(result.lines.map((l) => l.purity), [8, 7, 7]);
      // Lines: 120 × (4 + 2 + 2) = 960; burst 150 + 2 removed cells × 5;
      // Pristine 1000 (the burst empties row 3); × 1.5 (streak 1); + 3.
      expect(result.points, 3 + ((960 + 150 + 10 + 1000) * 1.5).floor());
      final meter = result.eventsOf<MeterChanged>().single;
      expect(meter.charge, 3);
      expect(meter.filled, isTrue);
      expect((meter.from, meter.to), (0, 0));
      expect(next.prismPending, isTrue);
      expect(next.meter, 0);
      expect(next.score, result.points);
      expect(next.streak, 1);
    });

    test('a burst turn alone charges 1', () {
      final s = stateOf(
        '''
        RRRRRRR.
        ........
        ..tt....
        ..tt....
        ........
        ........
        ........
        ........''',
        left: piece(PieceShape.mono, amber),
        middle: piece(PieceShape.mono, verdant),
      );
      // Row 0 clears (purity 7) but holds no gem: no burst, no charge.
      final (_, r1) = play(s, 0, 7);
      expect(r1.gemsBurst, 0);
      expect(r1.eventsOf<MeterChanged>(), isEmpty, reason: 'no charge');

      final s2 = stateOf(
        '''
        RRtt.RRR
        ..tt....
        ${'.' * 48}''',
        left: piece(PieceShape.mono, amber),
        middle: piece(PieceShape.mono, verdant),
        turn: 2,
      );
      final (n2, r2) = play(s2, 0, 4);
      expect(r2.gemsBurst, 1);
      expect(r2.eventsOf<MeterChanged>().single.charge, 1);
      expect(n2.meter, 1);
    });

    test('a 3-line clear alone charges 1', () {
      final s = stateOf(
        '''
        RAVTORA.
        AVTORAV.
        VTORAVT.
        ${'.' * 40}''',
        left: piece(PieceShape.i3V, orchid),
        middle: piece(PieceShape.mono, verdant),
      );
      final (next, result) = play(s, 0, 7);
      expect(result.linesCleared, 3);
      expect(result.prismLines, 0);
      expect(result.eventsOf<MeterChanged>().single.charge, 1);
      expect(next.meter, 1);
    });

    test('meter overflow: 2 Prism lines with the meter at 2', () {
      final s = stateOf(
        '''
        RRRRRRR.
        .......R
        .......R
        .......R
        .......R
        .......R
        .......R
        .......R''',
        left: piece(PieceShape.mono, ember),
        middle: piece(PieceShape.mono, verdant),
      ).copyWith(meter: 2);
      final (next, result) = play(s, 0, 7);
      expect(result.prismLines, 2);
      expect(result.gemsBurst, 0);
      final meter = result.eventsOf<MeterChanged>().single;
      expect((meter.from, meter.to, meter.charge), (2, 1, 2));
      expect(meter.filled, isTrue);
      expect(next.prismPending, isTrue);
      expect(next.meter, 1);
      // Pristine: (2 × 100 × 4 + 1000) × 1.5 + 1.
      expect(next.board.isEmpty, isTrue);
      expect(result.points, 2701);
    });

    test('the multiplier uses the streak after this turn', () {
      final s = stateOf(
        'RAVTORA.${'.' * 56}',
        left: piece(PieceShape.mono, orchid),
        middle: piece(PieceShape.mono, verdant),
      ).copyWith(streak: 3, miss: 1);
      final (next, result) = play(s, 0, 7);
      // Streak 3 → 4: × 3, on 80 for the line plus 1000 for Pristine.
      expect(next.streak, 4);
      expect(next.miss, 0);
      final scored = result.eventsOf<Scored>().single;
      expect(scored.breakdown.multiplier, 3);
      expect(result.points, 1 + 240 + 3000);
      final streak = result.eventsOf<StreakChanged>().single;
      expect((streak.from, streak.to, streak.miss), (3, 4, 0));
    });

    test('two turns without a clear reset the streak', () {
      final s = stateOf(
        emptyBoard,
        left: piece(PieceShape.mono, orchid),
        middle: piece(PieceShape.mono, verdant),
        right: piece(PieceShape.mono, amber),
      ).copyWith(streak: 3);
      final engine = GameEngine();
      final (s1, r1) = engine.place(s, TraySlot.left, 0, 0);
      expect((s1.streak, s1.miss), (3, 1));
      expect(r1.points, 1);
      final (s2, r2) = engine.place(s1, TraySlot.middle, 5, 5);
      expect((s2.streak, s2.miss), (0, 0));
      expect(r2.eventsOf<StreakChanged>().single.broken, isTrue);
    });

    test('score and best accumulate', () {
      final s = stateOf(
        emptyBoard,
        left: piece(PieceShape.o2, orchid),
        middle: piece(PieceShape.i3H, verdant),
        right: piece(PieceShape.mono, amber),
      ).copyWith(score: 100, best: 102);
      final engine = GameEngine();
      final (s1, _) = engine.place(s, TraySlot.left, 0, 0);
      expect((s1.score, s1.best), (104, 104));
      final (s2, r2) = engine.place(s1, TraySlot.middle, 4, 0);
      expect((s2.score, s2.best), (107, 107));
      expect(r2.eventsOf<Scored>().single.total, 107);
    });
  });

  group('§2.4 steps 11–12 — tray and game over', () {
    test('the placed piece leaves the tray; no deal while pieces remain', () {
      final s = stateOf(
        emptyBoard,
        left: piece(PieceShape.mono, orchid),
        middle: piece(PieceShape.mono, verdant),
      );
      final (next, result) = play(s, 0, 0);
      expect(next.tray[TraySlot.left], isNull);
      expect(next.tray[TraySlot.middle], piece(PieceShape.mono, verdant));
      expect(result.eventsOf<Dealt>(), isEmpty);
      expect(next.rngState, s.rngState);
    });

    test('an empty tray deals 3 pieces from the Rng, deterministically', () {
      final s = stateOf(emptyBoard, left: piece(PieceShape.mono, orchid));
      final (a, ra) = play(s, 0, 0);
      final (b, rb) = play(s, 0, 0);
      final dealt = ra.eventsOf<Dealt>().single;
      expect(dealt.pieces, hasLength(3));
      expect(dealt.pieces.any((p) => p.isPrism), isFalse);
      expect(a.tray.pieces, dealt.pieces);
      expect(a.rngState, isNot(s.rngState));
      expect(b, a);
      expect(rb.toJson(), ra.toJson());
    });

    test('prismPending puts the Prism Piece in the right slot', () {
      final s = stateOf(
        emptyBoard,
        left: piece(PieceShape.mono, orchid),
      ).copyWith(prismPending: true);
      final (next, result) = play(s, 0, 0);
      final dealt = result.eventsOf<Dealt>().single;
      expect(dealt.pieces.last, const Piece.prism());
      expect(next.tray[TraySlot.right], const Piece.prism());
      expect(next.prismPending, isFalse);
    });

    test('a meter filled on the turn that empties the tray deals the Prism '
        'Piece at once', () {
      final s = stateOf(_threeSourceBoard, left: piece(PieceShape.i3V, ember));
      final (next, result) = play(s, 0, 7);
      expect(types(result).sublist(5), ['meterChanged', 'dealt']);
      expect(next.tray[TraySlot.right], const Piece.prism());
      expect(next.prismPending, isFalse);
    });

    test('game over when no remaining piece fits', () {
      final s = stateOf(
        _noDominoBoard,
        left: piece(PieceShape.mono, amber),
        middle: piece(PieceShape.dominoH, verdant),
        right: piece(PieceShape.dominoV, tide),
      );
      final (next, result) = play(s, 0, 0);
      expect(result.linesCleared, 0);
      expect(types(result).last, 'gameOver');
      expect(result.isGameOver, isTrue);
      expect(result.eventsOf<GameOver>().single.finalScore, next.score);
      expect(next.isOver, isTrue);

      final (after, rejected) = GameEngine().place(next, TraySlot.middle, 0, 4);
      expect(rejected.rejection, PlacementRejection.gameOver);
      expect(identical(after, next), isTrue);
    });

    test('not over while one remaining piece still fits', () {
      final s = stateOf(
        _noDominoBoard,
        left: piece(PieceShape.mono, amber),
        middle: piece(PieceShape.dominoH, verdant),
        right: piece(PieceShape.mono, tide),
      );
      final (next, result) = play(s, 0, 0);
      expect(result.isGameOver, isFalse);
      expect(next.isOver, isFalse);
    });

    test('fitsAnywhere checks every anchor', () {
      final b = board(_noDominoBoard);
      expect(GameEngine.fitsAnywhere(b, PieceShape.mono), isTrue);
      expect(GameEngine.fitsAnywhere(b, PieceShape.dominoH), isFalse);
      expect(GameEngine.fitsAnywhere(b, PieceShape.dominoV), isFalse);
      expect(
        GameEngine.fitsAnywhere(BoardState.empty(), PieceShape.o3),
        isTrue,
      );
    });

    test('a full turn emits every step in §2.4 order', () {
      final s = stateOf(_threeSourceBoard, left: piece(PieceShape.i3V, ember));
      final (_, result) = play(s, 0, 7);
      expect(types(result), [
        'placed',
        'linesCleared',
        'gemBurst',
        'scored',
        'streakChanged',
        'meterChanged',
        'dealt',
      ]);
    });
  });

  group('Undo §2.10', () {
    test('undo restores the previous state completely', () {
      final s = stateOf(
        _threeSourceBoard,
        left: piece(PieceShape.i3V, ember),
        middle: piece(PieceShape.mono, verdant),
      ).copyWith(streak: 2, miss: 1, meter: 1, score: 500);
      final engine = GameEngine();
      final (next, _) = engine.place(s, TraySlot.left, 0, 7);
      expect(next, isNot(s));
      expect(engine.canUndo, isTrue);
      final restored = engine.undo();
      expect(restored, s);
      expect(restored!.score, 500);
      expect((restored.streak, restored.miss, restored.meter), (2, 1, 1));
      expect(restored.prismPending, isFalse);
      expect(restored.tray, s.tray);
    });

    test('undo also restores the generator after a deal', () {
      final s = stateOf(emptyBoard, left: piece(PieceShape.mono, orchid));
      final engine = GameEngine();
      final (dealtState, _) = engine.place(s, TraySlot.left, 0, 0);
      final restored = engine.undo()!;
      expect(restored.rngState, s.rngState);
      // Replaying the same move deals the same pieces again.
      final (again, _) = engine.place(restored, TraySlot.left, 0, 0);
      expect(again, dealtState);
    });

    test('a chained undo is rejected', () {
      final s = stateOf(
        emptyBoard,
        left: piece(PieceShape.mono, orchid),
        middle: piece(PieceShape.mono, verdant),
        right: piece(PieceShape.mono, amber),
      );
      final engine = GameEngine();
      final (s1, _) = engine.place(s, TraySlot.left, 0, 0);
      final (s2, _) = engine.place(s1, TraySlot.middle, 0, 1);
      expect(engine.undo(), s1);
      expect(engine.canUndo, isFalse);
      expect(engine.undo(), isNull, reason: 'cannot undo twice in a row');
      expect(s2.turn, 2);
    });

    test('undo is available again after the next placement', () {
      final s = stateOf(
        emptyBoard,
        left: piece(PieceShape.mono, orchid),
        middle: piece(PieceShape.mono, verdant),
      );
      final engine = GameEngine();
      final (s1, _) = engine.place(s, TraySlot.left, 0, 0);
      expect(engine.undo(), s);
      final (s1b, _) = engine.place(s, TraySlot.middle, 3, 3);
      expect(engine.undo(), s);
      expect(s1b, isNot(s1));
    });

    test('a rejected move neither creates nor consumes the snapshot', () {
      final s = stateOf(emptyBoard, left: piece(PieceShape.o3, orchid));
      final engine = GameEngine();
      engine.place(s, TraySlot.left, 7, 7);
      expect(engine.canUndo, isFalse);
      engine.place(s, TraySlot.left, 0, 0);
      engine.place(s, TraySlot.middle, 0, 0);
      expect(engine.undo(), s);
    });

    test('clearUndo forgets the snapshot', () {
      final s = stateOf(emptyBoard, left: piece(PieceShape.mono, orchid));
      final engine = GameEngine()..place(s, TraySlot.left, 0, 0);
      engine.clearUndo();
      expect(engine.undo(), isNull);
    });
  });
}
