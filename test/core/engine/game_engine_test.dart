import 'dart:convert';

import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

import 'engine_test_helpers.dart';

void main() {
  group('§2.4 step 1 — validate', () {
    test('out of bounds on the right is rejected without changing state', () {
      final s = stateOf(emptyBoard, left: piece(PieceShape.i3H, ember));
      final (next, result) = play(s, 0, 6);
      expect(result.accepted, isFalse);
      expect(result.rejection, PlacementRejection.outOfBounds);
      expect(result.events, isEmpty);
      expect(identical(next, s), isTrue);
    });

    test('out of bounds at the bottom and at negative anchors', () {
      final s = stateOf(emptyBoard, left: piece(PieceShape.dominoV, ember));
      expect(play(s, 7, 0).$2.rejection, PlacementRejection.outOfBounds);
      expect(play(s, -1, 0).$2.rejection, PlacementRejection.outOfBounds);
      expect(play(s, 0, -1).$2.rejection, PlacementRejection.outOfBounds);
      expect(play(s, 0, 8).$2.rejection, PlacementRejection.outOfBounds);
      expect(play(s, 6, 7).$2.accepted, isTrue);
    });

    test('overlapping a block is rejected', () {
      final s = stateOf('''
        ........
        .R......
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.o2, amber));
      final (next, result) = play(s, 0, 0);
      expect(result.rejection, PlacementRejection.occupied);
      expect(identical(next, s), isTrue);
      expect(play(s, 0, 2).$2.accepted, isTrue);
    });

    const nonEmpty = {
      'block': 'R',
      'gem': 'r',
      'ice': 'I',
      'stone': 'S',
      'stoneCracked': 's',
    };
    for (final MapEntry(key: kind, value: ch) in nonEmpty.entries) {
      test('a $kind cell can not be covered', () {
        final gemRow = ch == 'r' ? 'rr......' : '........';
        final s = stateOf('''
          ${ch == 'r' ? 'rr' : '$ch.'}......
          $gemRow
          ........
          ........
          ........
          ........
          ........
          ........''', left: piece(PieceShape.mono, verdant));
        final (next, result) = play(s, 0, 0);
        expect(result.rejection, PlacementRejection.occupied);
        expect(identical(next, s), isTrue);
      });
    }

    test('an empty tray slot is rejected', () {
      final s = stateOf(emptyBoard, left: piece(PieceShape.mono, ember));
      final (_, result) = GameEngine().place(s, TraySlot.middle, 0, 0);
      expect(result.rejection, PlacementRejection.emptySlot);
    });

    test('a finished run rejects every move', () {
      final s = stateOf(
        emptyBoard,
        left: piece(PieceShape.mono, ember),
      ).copyWith(isOver: true);
      expect(play(s, 0, 0).$2.rejection, PlacementRejection.gameOver);
    });

    test('the anchor is the bounding box top-left, not the first cell', () {
      // corner3_c is `.#` / `##`: its (0,0) is a hole, so a block there
      // does not block it.
      final s = stateOf('''
        R.......
        ........
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.corner3C, tide));
      final (next, result) = play(s, 0, 0);
      expect(result.accepted, isTrue);
      expect(result.eventsOf<Placed>().single.cells, [(0, 1), (1, 0), (1, 1)]);
      expectBoard(next, '''
        RT......
        TT......
        ........
        ........
        ........
        ........
        ........
        ........''');
      expect(GameEngine.canPlace(s.board, PieceShape.corner3A, 0, 0), isFalse);
      expect(GameEngine.canPlace(s.board, PieceShape.corner3C, 0, 0), isTrue);
    });
  });

  group('§2.4 step 2 — place', () {
    test('writes blocks with the piece color and placementId turn + 1', () {
      final s = stateOf(
        emptyBoard,
        left: piece(PieceShape.l4A, orchid),
        turn: 6,
      );
      final (next, result) = play(s, 2, 3);
      final placed = result.eventsOf<Placed>().single;
      expect(placed.placementId, 7);
      expect(placed.color, orchid);
      expect(placed.slot, TraySlot.left);
      expect((placed.row, placed.col), (2, 3));
      expect(placed.cells, GameEngine.footprint(PieceShape.l4A, 2, 3));
      for (final (r, c) in placed.cells) {
        expect(
          next.board.cellAt(r, c),
          const Cell.block(orchid, placementId: 7),
        );
      }
      expect(next.board.filledCount, 4);
      expect(next.turn, 7);
      expect(types(result), ['placed', 'scored', 'streakChanged', 'dealt']);
      expect(result.cellsPlaced, 4);
    });

    test('the input state is not modified (immutability)', () {
      final s = stateOf(emptyBoard, left: piece(PieceShape.o3, amber));
      final before = jsonEncode(s.toJson());
      play(s, 0, 0);
      expect(jsonEncode(s.toJson()), before);
      expect(s.board.isEmpty, isTrue);
    });

    test('preset cells keep placementId 0; each placement gets a new id', () {
      final s = stateOf('''
        A.......
        ........
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, ember));
      final (s1, _) = play(s, 0, 2);
      final (s2, _) = play(
        s1.copyWith(tray: Tray([piece(PieceShape.mono, ember), null, null])),
        0,
        4,
      );
      expect(s2.board.cellAt(0, 0).placementId, 0);
      expect(s2.board.cellAt(0, 2).placementId, 1);
      expect(s2.board.cellAt(0, 4).placementId, 2);
    });
  });

  group('§2.4 step 4 — Gem Fusion', () {
    for (final shape in [PieceShape.o2, PieceShape.o3, PieceShape.rect2x3]) {
      test('a lone ${shape.id} never fuses (one placement)', () {
        final s = stateOf(emptyBoard, left: piece(shape, verdant));
        final (next, result) = play(s, 2, 2);
        expect(result.eventsOf<Fused>(), isEmpty);
        expect(next.board.gems, isEmpty);
        expect(next.board.filledCount, shape.cellCount);
      });
    }

    test('an o2 beside same-color cells from another placement fuses', () {
      // A dominoV (placement 3) at column 0, then an o2 at columns 1–2: the
      // row-major scan fuses the window at (0,0) first, so the o2's right
      // column stays as blocks.
      final s = stateOf(
        '''
        R.......
        R.......
        ........
        ........
        ........
        ........
        ........
        ........''',
        placements: '''
        3.......
        3.......
        ........
        ........
        ........
        ........
        ........
        ........''',
        left: piece(PieceShape.o2, ember),
        turn: 3,
      );
      final (next, result) = play(s, 0, 1);
      final fused = result.eventsOf<Fused>().single;
      expect((fused.row, fused.col), (0, 0));
      expect(fused.color, ember);
      expect(fused.placementIds, [3, 4]);
      expectBoard(next, '''
        rrR.....
        rrR.....
        ........
        ........
        ........
        ........
        ........
        ........''');
      expect(types(result), [
        'placed',
        'fused',
        'scored',
        'streakChanged',
        'dealt',
      ]);
    });

    test('3 preset cells plus 1 placed cell fuse', () {
      final s = stateOf('''
        ........
        ........
        ...TT...
        ...T....
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, tide));
      final (next, result) = play(s, 3, 4);
      expect(result.eventsOf<Fused>().single.placementIds, [0, 1]);
      expect(
        next.board.gems.single,
        const Gem(id: 1, row: 2, col: 3, color: tide),
      );
      // Gem cells keep the placementId of the block they were fused from.
      expect(next.board.cellAt(2, 3).placementId, 0);
      expect(next.board.cellAt(3, 4).placementId, 1);
    });

    test('4 same-color cells from one placement (a preset) never fuse', () {
      final s = stateOf('''
        AA......
        AA......
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, amber));
      final (next, result) = play(s, 7, 7);
      expect(result.eventsOf<Fused>(), isEmpty);
      expect(next.board.gems, isEmpty);
    });

    test('mixed colors never fuse', () {
      final s = stateOf('''
        RR......
        R.......
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, amber));
      final (_, result) = play(s, 1, 1);
      expect(result.eventsOf<Fused>(), isEmpty);
    });

    test('scan order: a 2×4 strip has 3 overlapping candidates → 2 gems', () {
      // Windows at (0,0), (0,1) and (0,2) all qualify. Row-major greedy
      // fusion takes (0,0), skips (0,1) (its cells are now gem) and takes
      // (0,2).
      final s = stateOf('''
        VVVV....
        ........
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.i4H, verdant));
      final (next, result) = play(s, 1, 0);
      final fused = result.eventsOf<Fused>();
      expect(
        [for (final f in fused) (f.gemId, f.row, f.col)],
        [(1, 0, 0), (2, 0, 2)],
      );
      expectBoard(next, '''
        vvvv....
        vvvv....
        ........
        ........
        ........
        ........
        ........
        ........''');
      expect(next.board.cellAt(0, 1).gemId, 1);
      expect(next.board.cellAt(0, 2).gemId, 2);
      expect(next.nextGemId, 3);
    });

    test('scan order: (0,1) wins over the overlapping (1,0) window', () {
      // The mono at (1,1) completes both windows; row-major order picks
      // (0,1), which turns (1,1) into a gem, so (1,0) no longer qualifies.
      final s = stateOf('''
        .OO.....
        O.O.....
        OO......
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, orchid));
      final (next, result) = play(s, 1, 1);
      final fused = result.eventsOf<Fused>().single;
      expect((fused.row, fused.col), (0, 1));
      expectBoard(next, '''
        .oo.....
        Ooo.....
        OO......
        ........
        ........
        ........
        ........
        ........''');
    });

    test('gem cells are never reused by a later window', () {
      final s = stateOf('''
        rrR.....
        rr......
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, ember));
      final (next, result) = play(s, 1, 2);
      expect(result.eventsOf<Fused>(), isEmpty);
      expect(next.board.gems, hasLength(1));
    });

    test(
      'fusion is not limited to the placed cells (anywhere on the board)',
      () {
        // A qualifying window from placements 2 and 3 in the top-left corner
        // fuses even though the piece lands in the far corner.
        final s = stateOf(
          '''
        AA......
        AA......
        ........
        ........
        ........
        ........
        ........
        ........''',
          placements: '''
        23......
        23......
        ........
        ........
        ........
        ........
        ........
        ........''',
          left: piece(PieceShape.mono, tide),
          turn: 3,
        );
        final (next, result) = play(s, 7, 7);
        final fused = result.eventsOf<Fused>().single;
        expect((fused.row, fused.col, fused.color), (0, 0, amber));
        expect(fused.placementIds, [2, 3]);
        expect(next.board.cellAt(7, 7).kind, CellKind.block);
      },
    );

    test('new gem ids continue above the gems already on the board', () {
      final s = stateOf('''
        tt......
        tt......
        ........
        ...OO...
        ...O....
        ........
        ........
        ........''', left: piece(PieceShape.mono, orchid));
      expect(s.nextGemId, 2);
      final (next, result) = play(s, 4, 4);
      expect(result.eventsOf<Fused>().single.gemId, 2);
      expect(next.nextGemId, 3);
      expect(next.gems.keys, [1, 2]);
    });
  });

  group('§2.4 step 5 — line detection', () {
    test('purity of a mixed line; ties go to the earlier enum color', () {
      final s = stateOf('''
        RRRAAAV.
        ........
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, verdant));
      final (_, result) = play(s, 0, 7);
      final line = result.lines.single;
      expect((line.axis, line.index), (LineAxis.row, 0));
      expect(line.purity, 3);
      expect(line.dominantColor, ember); // ember 3 = amber 3 → ember first
      expect(line.isPrism, isFalse);
    });

    test('tie-break between verdant and tide picks verdant', () {
      final s = stateOf('''
        TTTTVVV.
        ........
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, verdant));
      final line = play(s, 0, 7).$2.lines.single;
      expect(line.purity, 4);
      expect(line.dominantColor, verdant);
    });

    test('a gem cell counts by its color: one-color line with a gem is '
        'a Prism line', () {
      final s = stateOf('''
        rrRRRRR.
        rr......
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, ember));
      final (_, result) = play(s, 0, 7);
      final line = result.lines.single;
      expect(line.purity, 8);
      expect(line.isPrism, isTrue);
      expect(line.dominantColor, ember);
      expect(result.prismLines, 1);
      expect(result.eventsOf<LinesCleared>().single.prismLines, [line]);
    });

    test('ice disqualifies a Prism line (purity 7)', () {
      final s = stateOf('''
        RRRRIRR.
        ........
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, ember));
      final line = play(s, 0, 7).$2.lines.single;
      expect(line.purity, 7);
      expect(line.isPrism, isFalse);
      expect(line.dominantColor, ember);
    });

    test('stone counts toward no color; a colorless full line has p = 0', () {
      // Column 7 is already full of ice and stone: detection scans every
      // line, not only the ones the piece touched.
      final s = stateOf('''
        .......S
        .......I
        .......s
        .......I
        .......S
        .......I
        .......S
        .......I''', left: piece(PieceShape.mono, amber));
      final (next, result) = play(s, 0, 0);
      final line = result.lines.single;
      expect((line.axis, line.index), (LineAxis.column, 7));
      expect(line.purity, 0);
      expect(line.dominantColor, isNull);
      expectBoard(next, '''
        A......s
        ........
        ........
        ........
        .......s
        ........
        .......s
        ........''');
    });

    test('an incomplete line is not detected', () {
      final s = stateOf('''
        RRRRRR..
        ........
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, ember));
      final (_, result) = play(s, 0, 6);
      expect(result.lines, isEmpty);
      expect(result.eventsOf<LinesCleared>(), isEmpty);
    });
  });

  group('§2.4 step 6 — clear', () {
    test('a full row and a full column: the shared cell is cleared once', () {
      final s = stateOf('''
        ...A....
        ...V....
        ...T....
        RAV.TORA
        ...O....
        ...R....
        ...A....
        ...V....''', left: piece(PieceShape.mono, tide));
      final (next, result) = play(s, 3, 3);
      final cleared = result.eventsOf<LinesCleared>().single;
      expect(cleared.rows, [3]);
      expect(cleared.cols, [3]);
      expect(cleared.cells, hasLength(15));
      expect({for (final c in cleared.cells) (c.row, c.col)}, hasLength(15));
      expect(
        cleared.cells.where((c) => (c.row, c.col) == (3, 3)),
        hasLength(1),
      );
      expect(result.linesCleared, 2);
      expect(next.board.isEmpty, isTrue); // no gravity, nothing else there
    });

    test('block, gem and ice become empty; other cells do not move', () {
      final s = stateOf('''
        ........
        ........
        ........
        ........
        ...O....
        ...O....
        ttIRAVO.
        tt......''', left: piece(PieceShape.mono, amber));
      final (next, result) = play(s, 6, 7);
      final cleared = result.eventsOf<LinesCleared>().single;
      expect(cleared.cells.every((c) => c.removed), isTrue);
      expect(
        cleared.cells.firstWhere((c) => c.col == 2).before,
        const Cell.ice(),
      );
      // Row 6 is gone; the gem's lower half went with its burst (step 7);
      // the column-3 blocks above stay where they were.
      expectBoard(next, '''
        ........
        ........
        ........
        ........
        ...O....
        ...O....
        ........
        ........''');
    });

    test('stone → cracked → empty over two clears', () {
      final s = stateOf('''
        S.AVTORA
        ........
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, ember));
      final (s1, r1) = play(s, 0, 1);
      final crack = r1.eventsOf<LinesCleared>().single.cells.first;
      expect((crack.row, crack.col), (0, 0));
      expect(crack.before, const Cell.stone());
      expect(crack.after, const Cell.stoneCracked());
      expect(crack.cracked, isTrue);
      expect(crack.removed, isFalse);
      expect(s1.board.cellAt(0, 0), const Cell.stoneCracked());

      final refilled = s1.copyWith(
        board: s1.board.withCells({
          for (var c = 1; c < 7; c++)
            (0, c): Cell.block(ChromaColor.values[c % 5], placementId: 0),
        }),
        tray: Tray([piece(PieceShape.mono, ember), null, null]),
      );
      final (s2, r2) = play(refilled, 0, 7);
      final gone = r2.eventsOf<LinesCleared>().single.cells.first;
      expect(gone.before, const Cell.stoneCracked());
      expect(gone.after, const Cell.empty());
      expect(s2.board.isEmpty, isTrue);
    });

    test('a stone in both a full row and a full column cracks only once', () {
      // Row 0 is already full; the mono completes column 0.
      final s = stateOf('''
        SRAVTORA
        A.......
        V.......
        T.......
        O.......
        R.......
        A.......
        ........''', left: piece(PieceShape.mono, verdant));
      final (next, result) = play(s, 7, 0);
      final cleared = result.eventsOf<LinesCleared>().single;
      expect(cleared.rows, [0]);
      expect(cleared.cols, [0]);
      expect(cleared.cells, hasLength(15));
      expect(next.board.cellAt(0, 0), const Cell.stoneCracked());
      expect(next.board.filledCount, 1);
    });
  });

  group('§2.4 step 7 — Gem Burst', () {
    test(
      'depth 1: a gem in a cleared line clears its 2 rows and 2 columns',
      () {
        final s = stateOf('''
        ..vvAROT
        ..vv..A.
        ...R....
        ........
        ...T....
        ........
        RR......
        ........''', left: piece(PieceShape.dominoH, ember));
        final (next, result) = play(s, 0, 0);
        expect(types(result), [
          'placed',
          'linesCleared',
          'gemBurst',
          'scored',
          'streakChanged',
          'meterChanged',
          'dealt',
        ]);
        final burst = result.eventsOf<GemBurst>().single;
        expect((burst.gemId, burst.depth), (1, 1));
        expect((burst.row, burst.col, burst.color), (0, 2, verdant));
        expect(burst.rows, [0, 1]);
        expect(burst.cols, [2, 3]);
        // Row 0 went in step 6; the burst takes row 1 (gem half + A) and
        // columns 2–3 (R at (2,3), T at (4,3)).
        expect(
          [for (final c in burst.cells) (c.row, c.col)],
          [(1, 2), (1, 3), (1, 6), (2, 3), (4, 3)],
        );
        expectBoard(next, '''
        ........
        ........
        ........
        ........
        ........
        ........
        RR......
        ........''');
        expect(next.board.gems, isEmpty);
        expect(result.gemsBurst, 1);
        expect(result.maxChainDepth, 1);
        expect(result.cellsClearedByBursts, 5);
      },
    );

    test('depth 2 and 3: a chain reaction through gems', () {
      final s = stateOf('''
        rr.AVTOR
        rr......
        ........
        ........
        vv..tt..
        vv..tt.O
        ........
        ........''', left: piece(PieceShape.mono, orchid));
      final (next, result) = play(s, 0, 2);
      final bursts = result.eventsOf<GemBurst>();
      expect(
        [for (final b in bursts) (b.gemId, b.depth)],
        [(1, 1), (2, 2), (3, 3)],
      );
      expect(bursts[0].cells, hasLength(6)); // its own lower half + gem 2
      expect(bursts[1].cells, hasLength(5)); // gem 3 + the orchid at (5,7)
      expect(bursts[2].cells, isEmpty); // everything in reach is gone
      expect(result.maxChainDepth, 3);
      expect(next.board.isEmpty, isTrue);
    });

    test('depth 2 only reaches gems in the burst area', () {
      final s = stateOf('''
        rr.AVTOR
        rr......
        ........
        ........
        vv......
        vv......
        ......tt
        ......tt''', left: piece(PieceShape.mono, orchid));
      final (next, result) = play(s, 0, 2);
      expect([for (final b in result.eventsOf<GemBurst>()) b.depth], [1, 2]);
      expect(next.board.gems.single.id, 3);
    });

    test('every gem bursts at most once per turn', () {
      // Gems 1 and 2 are both in row 0 (wave 1) and inside each other's
      // burst area. Gem 3 is hit by both of them and still bursts once, at
      // depth 2.
      final s = stateOf('''
        rrttAVO.
        rrtt....
        ........
        ........
        .oo.....
        .oo.....
        ........
        ........''', left: piece(PieceShape.mono, amber));
      final (next, result) = play(s, 0, 7);
      final bursts = result.eventsOf<GemBurst>();
      expect(
        [for (final b in bursts) (b.gemId, b.depth)],
        [(1, 1), (2, 1), (3, 2)],
      );
      expect(next.board.isEmpty, isTrue);
    });

    test('cell-cleared-once: a burst never clears a cell cleared earlier in '
        'the turn', () {
      // The stone at (0,5) cracks in step 6 and the gem's burst sweeps row
      // 0 again: it stays cracked. The stone at (1,6) is hit only by the
      // burst, so it cracks too.
      final s = stateOf('''
        rr.AVSOR
        rr....S.
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, tide));
      final (next, result) = play(s, 0, 2);
      final lineCells = result.eventsOf<LinesCleared>().single.cells;
      final burstCells = result.eventsOf<GemBurst>().single.cells;
      final linePos = {for (final c in lineCells) (c.row, c.col)};
      final burstPos = {for (final c in burstCells) (c.row, c.col)};
      expect(linePos.intersection(burstPos), isEmpty);
      expect(burstPos, {(1, 0), (1, 1), (1, 6)});
      expectBoard(next, '''
        .....s..
        ......s.
        ........
        ........
        ........
        ........
        ........
        ........''');
    });

    test('bursts apply the ice and stone rules', () {
      final s = stateOf('''
        rr.AVTOR
        rr......
        I.......
        .S......
        .s......
        ........
        ........
        ........''', left: piece(PieceShape.mono, amber));
      final (next, result) = play(s, 0, 2);
      final burst = result.eventsOf<GemBurst>().single;
      final byPos = {for (final c in burst.cells) (c.row, c.col): c};
      expect(byPos[(2, 0)]!.after, const Cell.empty());
      expect(byPos[(3, 1)]!.after, const Cell.stoneCracked());
      expect(byPos[(4, 1)]!.after, const Cell.empty());
      expect(next.board.cellAt(3, 1), const Cell.stoneCracked());
    });

    test('fusion and a line clear in the same turn burst immediately', () {
      // The mono completes both the 2×2 (with 3 preset cells) and row 0.
      final s = stateOf('''
        R.AVTORA
        RR......
        ........
        ........
        ........
        ........
        ........
        ........''', left: piece(PieceShape.mono, ember));
      final (next, result) = play(s, 0, 1);
      expect(types(result), [
        'placed',
        'fused',
        'linesCleared',
        'gemBurst',
        'scored',
        'streakChanged',
        'meterChanged',
        'dealt',
      ]);
      final fused = result.eventsOf<Fused>().single;
      final burst = result.eventsOf<GemBurst>().single;
      expect(burst.gemId, fused.gemId);
      expect(burst.depth, 1);
      expect(result.gemsFused, 1);
      expect(next.board.isEmpty, isTrue);
    });
  });

  group('ResolutionResult & GameState', () {
    test('same state and move give an identical event log (determinism)', () {
      GameState fresh() => stateOf('''
        rrttAVO.
        rrtt....
        ........
        ........
        .oo.....
        .oo.....
        ........
        ........''', left: piece(PieceShape.mono, amber));
      final (a, ra) = play(fresh(), 0, 7);
      final (b, rb) = play(fresh(), 0, 7);
      expect(jsonEncode(ra.toJson()), jsonEncode(rb.toJson()));
      expect(a, b);
    });

    test('GameState JSON round-trip and value equality', () {
      final s =
          stateOf(
            '''
        rrS.....
        rrIs....
        ........
        ........
        ........
        ........
        ........
        ........''',
            left: piece(PieceShape.t4A, tide),
            right: const Piece.prism(),
          ).copyWith(
            score: 1234,
            best: 5000,
            streak: 2,
            miss: 1,
            meter: 2,
            prismPending: true,
            turn: 17,
            mode: GameMode.daily,
          );
      final json = jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>;
      final back = GameState.fromJson(json);
      expect(back, s);
      expect(back.hashCode, s.hashCode);
      expect(back.gems[1], const Gem(id: 1, row: 0, col: 0, color: ember));
      expect(back.rng.state, s.rngState);
      expect(s.copyWith(score: 1), isNot(s));
    });

    test('rejected results summarize to zero', () {
      const r = ResolutionResult.rejected(PlacementRejection.occupied);
      expect(r.accepted, isFalse);
      expect(r.cellsPlaced, 0);
      expect(r.linesCleared, 0);
      expect(r.gemsBurst, 0);
      expect(r.maxChainDepth, 0);
      expect(r.points, 0);
      expect(r.isGameOver, isFalse);
      expect(r.toJson(), {'rejected': 'occupied', 'events': <Object?>[]});
    });

    test('clearResult follows the step-6 table', () {
      expect(GameEngine.clearResult(const Cell.empty()), isNull);
      expect(
        GameEngine.clearResult(const Cell.block(ember, placementId: 3)),
        const Cell.empty(),
      );
      expect(
        GameEngine.clearResult(const Cell.gem(tide, gemId: 1)),
        const Cell.empty(),
      );
      expect(GameEngine.clearResult(const Cell.ice()), const Cell.empty());
      expect(
        GameEngine.clearResult(const Cell.stone()),
        const Cell.stoneCracked(),
      );
      expect(
        GameEngine.clearResult(const Cell.stoneCracked()),
        const Cell.empty(),
      );
    });
  });
}
