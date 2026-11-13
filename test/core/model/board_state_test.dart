import 'dart:convert';

import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

/// Every cell kind, both colors cases and a gem, in one board.
const String mixedAscii = '''
RAVTO...
rr.ISs..
rr......
........
..tt....
..tt....
........
OOOOOOOO''';

void main() {
  group('ChromaColor (§2.2)', () {
    test('exact enum order (used for tie-breaks)', () {
      expect(ChromaColor.values.map((c) => c.name), [
        'ember',
        'amber',
        'verdant',
        'tide',
        'orchid',
      ]);
    });

    test('ASCII letters R/A/V/T/O, either case', () {
      expect(ChromaColor.values.map((c) => c.asciiLetter).join(), 'RAVTO');
      expect(ChromaColor.fromAsciiLetter('t'), ChromaColor.tide);
      expect(ChromaColor.fromAsciiLetter('O'), ChromaColor.orchid);
      expect(ChromaColor.fromAsciiLetter('S'), isNull);
      expect(ChromaColor.fromAsciiLetter('.'), isNull);
    });
  });

  group('Cell (§2.1)', () {
    test('CellKind has the 6 kinds; only block and gem are colored', () {
      expect(CellKind.values.map((k) => k.name), [
        'empty',
        'block',
        'gem',
        'ice',
        'stone',
        'stoneCracked',
      ]);
      expect(CellKind.values.where((k) => k.isColored), [
        CellKind.block,
        CellKind.gem,
      ]);
    });

    test('value equality and const canonicalization', () {
      expect(identical(const Cell.empty(), const Cell.empty()), isTrue);
      expect(
        const Cell.block(ChromaColor.amber, placementId: 3),
        Cell.block(ChromaColor.amber, placementId: 1 + 2),
      );
      expect(
        const Cell.block(ChromaColor.amber, placementId: 3),
        isNot(const Cell.block(ChromaColor.amber, placementId: 4)),
      );
      expect(
        const Cell.gem(ChromaColor.tide, gemId: 1),
        isNot(const Cell.gem(ChromaColor.tide, gemId: 2)),
      );
      expect(const Cell.stone(), isNot(const Cell.stoneCracked()));
      expect(
        const Cell.ice().hashCode,
        Cell.fromJson(const Cell.ice().toJson()).hashCode,
      );
    });

    test('isEmpty / isFilled', () {
      expect(const Cell.empty().isEmpty, isTrue);
      for (final cell in const [
        Cell.block(ChromaColor.ember, placementId: 0),
        Cell.gem(ChromaColor.ember, gemId: 1),
        Cell.ice(),
        Cell.stone(),
        Cell.stoneCracked(),
      ]) {
        expect(cell.isFilled, isTrue, reason: '$cell');
      }
    });

    test('recolored keeps placementId and gemId; colorless cells throw', () {
      const block = Cell.block(ChromaColor.ember, placementId: 7);
      expect(
        block.recolored(ChromaColor.orchid),
        const Cell.block(ChromaColor.orchid, placementId: 7),
      );
      const gem = Cell.gem(ChromaColor.tide, gemId: 4, placementId: 2);
      expect(
        gem.recolored(ChromaColor.amber),
        const Cell.gem(ChromaColor.amber, gemId: 4, placementId: 2),
      );
      expect(
        () => const Cell.ice().recolored(ChromaColor.ember),
        throwsStateError,
      );
    });

    test('JSON round-trip for every kind', () {
      for (final cell in const [
        Cell.empty(),
        Cell.block(ChromaColor.verdant, placementId: 12),
        Cell.gem(ChromaColor.orchid, gemId: 3, placementId: 5),
        Cell.gem(ChromaColor.orchid, gemId: 3),
        Cell.ice(),
        Cell.stone(),
        Cell.stoneCracked(),
      ]) {
        final json = jsonDecode(jsonEncode(cell.toJson()));
        expect(Cell.fromJson(json as Map<String, Object?>), cell);
      }
    });
  });

  group('BoardState', () {
    test('empty board: 64 empty cells, isEmpty, filledCount 0', () {
      final board = BoardState.empty();
      expect(board.cells, hasLength(64));
      expect(board.isEmpty, isTrue);
      expect(board.filledCount, 0);
      expect(board.gems, isEmpty);
      expect(board.colorCounts.values.every((n) => n == 0), isTrue);
    });

    test('fromCells rejects a wrong length', () {
      expect(
        () => BoardState.fromCells(List.filled(63, const Cell.empty())),
        throwsArgumentError,
      );
    });

    test('is immutable: cells cannot be modified, withCell copies', () {
      final board = BoardState.empty();
      expect(() => board.cells[0] = const Cell.ice(), throwsUnsupportedError);
      final next = board.withCell(2, 3, const Cell.stone());
      expect(board.cellAt(2, 3), const Cell.empty());
      expect(next.cellAt(2, 3), const Cell.stone());
      expect(next.filledCount, 1);
      expect(next.isEmpty, isFalse);
    });

    test('withCells applies a batch; empty batch returns the same board', () {
      final board = BoardState.empty();
      expect(identical(board.withCells({}), board), isTrue);
      final next = board.withCells({
        (0, 0): const Cell.block(ChromaColor.ember, placementId: 1),
        (7, 7): const Cell.ice(),
        (3, 4): const Cell.stoneCracked(),
      });
      expect(next.cellAt(0, 0).color, ChromaColor.ember);
      expect(next.cellAt(7, 7).kind, CellKind.ice);
      expect(next.cellAt(3, 4).kind, CellKind.stoneCracked);
      expect(next.filledCount, 3);
    });

    test(
      'bounds: inBounds, cellAt and withCell reject outside coordinates',
      () {
        expect(BoardState.inBounds(0, 0), isTrue);
        expect(BoardState.inBounds(7, 7), isTrue);
        expect(BoardState.inBounds(8, 0), isFalse);
        expect(BoardState.inBounds(0, -1), isFalse);
        final board = BoardState.empty();
        expect(() => board.cellAt(8, 0), throwsRangeError);
        expect(() => board.withCell(0, 8, const Cell.ice()), throwsRangeError);
        expect(() => board.row(8), throwsRangeError);
        expect(() => board.column(-1), throwsRangeError);
      },
    );

    test('row and column iterators follow (row, col) with (0,0) top-left', () {
      final board = BoardState.fromAscii(mixedAscii);
      expect(board.row(0).map((c) => c.asciiChar).join(), 'RAVTO...');
      expect(board.column(0).map((c) => c.asciiChar).join(), 'Rrr....O');
      expect(board.rows, hasLength(8));
      expect(board.columns, hasLength(8));
      expect(
        board.rows.last.every((c) => c.color == ChromaColor.orchid),
        isTrue,
      );
      for (var c = 0; c < 8; c++) {
        expect(board.columns.elementAt(c), board.column(c));
      }
    });

    test('filledCount counts every non-empty kind', () {
      final board = BoardState.fromAscii(mixedAscii);
      // 5 blocks + 4 gem + I S s + 4 gem + 8 blocks
      expect(board.filledCount, 5 + 4 + 3 + 4 + 8);
    });

    test('colorCounts counts blocks and gems, all 5 keys in enum order', () {
      final counts = BoardState.fromAscii(mixedAscii).colorCounts;
      expect(counts.keys, ChromaColor.values);
      expect(counts, {
        ChromaColor.ember: 1 + 4,
        ChromaColor.amber: 1,
        ChromaColor.verdant: 1,
        ChromaColor.tide: 1 + 4,
        ChromaColor.orchid: 1 + 8,
      });
    });

    test('gems are derived from cells, sorted by id, top-left positioned', () {
      final board = BoardState.fromAscii(mixedAscii, firstGemId: 10);
      expect(board.gems, const [
        Gem(id: 10, row: 1, col: 0, color: ChromaColor.ember),
        Gem(id: 11, row: 4, col: 2, color: ChromaColor.tide),
      ]);
      expect(
        board.cellAt(2, 1),
        const Cell.gem(ChromaColor.ember, gemId: 10, placementId: 0),
      );
    });

    test('ASCII rendering: . R/A/V/T/O lower-case gems I S s', () {
      final board = BoardState.empty().withCells({
        (0, 0): const Cell.block(ChromaColor.ember, placementId: 1),
        (0, 1): const Cell.block(ChromaColor.amber, placementId: 1),
        (0, 2): const Cell.block(ChromaColor.verdant, placementId: 2),
        (0, 3): const Cell.block(ChromaColor.tide, placementId: 2),
        (0, 4): const Cell.block(ChromaColor.orchid, placementId: 3),
        (1, 0): const Cell.gem(ChromaColor.orchid, gemId: 1),
        (1, 1): const Cell.ice(),
        (1, 2): const Cell.stone(),
        (1, 3): const Cell.stoneCracked(),
      });
      expect(
        board.toAscii(),
        'RAVTO...\n'
        'oISs....\n'
        '........\n'
        '........\n'
        '........\n'
        '........\n'
        '........\n'
        '........',
      );
    });

    test('ASCII round-trip and whitespace tolerance', () {
      final board = BoardState.fromAscii(mixedAscii);
      expect(board.toAscii(), mixedAscii);
      expect(BoardState.fromAscii(board.toAscii()), board);
      final spaced = mixedAscii.split('').join(' ');
      expect(BoardState.fromAscii(spaced), board);
    });

    test('fromAscii sets placementId on blocks and rejects bad input', () {
      final board = BoardState.fromAscii(mixedAscii, placementId: 9);
      expect(board.cellAt(0, 0).placementId, 9);
      expect(() => BoardState.fromAscii('RA'), throwsFormatException);
      expect(
        () => BoardState.fromAscii(mixedAscii.replaceFirst('.', 'X')),
        throwsFormatException,
      );
      // A lone gem letter is not a 2×2.
      expect(() => BoardState.fromAscii('r${'.' * 63}'), throwsFormatException);
      // Mixed-color 2×2 is not a gem.
      expect(
        () => BoardState.fromAscii('ra${'.' * 6}ra${'.' * 54}'),
        throwsFormatException,
      );
    });

    test('adjacent same-color gems split in row-major order', () {
      final board = BoardState.fromAscii('''
        vvvv....
        vvvv....
        ........
        ........
        ........
        ........
        ........
        ........''');
      expect(board.gems.map((g) => (g.id, g.row, g.col)), [
        (1, 0, 0),
        (2, 0, 2),
      ]);
    });

    test('JSON round-trip preserves every cell', () {
      final board = BoardState.fromAscii(
        mixedAscii,
        placementId: 4,
      ).withCell(5, 5, const Cell.block(ChromaColor.amber, placementId: 77));
      final json = jsonDecode(jsonEncode(board.toJson()));
      final back = BoardState.fromJson(json as Map<String, Object?>);
      expect(back, board);
      expect(back.hashCode, board.hashCode);
      expect(back.cellAt(5, 5).placementId, 77);
      expect(back.gems, board.gems);
    });

    test('equality is by value', () {
      expect(BoardState.empty(), BoardState.fromAscii('.' * 64));
      expect(
        BoardState.empty(),
        isNot(BoardState.empty().withCell(0, 0, const Cell.ice())),
      );
    });
  });

  group('Gem', () {
    test('covers its 2×2 cells row-major', () {
      const gem = Gem(id: 1, row: 3, col: 5, color: ChromaColor.amber);
      expect(gem.cells, [(3, 5), (3, 6), (4, 5), (4, 6)]);
      expect(
        gem.toCell(placementId: 2),
        const Cell.gem(ChromaColor.amber, gemId: 1, placementId: 2),
      );
    });

    test('JSON round-trip and value equality', () {
      const gem = Gem(id: 8, row: 6, col: 0, color: ChromaColor.verdant);
      final json = jsonDecode(jsonEncode(gem.toJson()));
      expect(Gem.fromJson(json as Map<String, Object?>), gem);
      expect(
        gem,
        isNot(const Gem(id: 8, row: 6, col: 1, color: ChromaColor.verdant)),
      );
    });
  });

  group('Piece', () {
    test('colored piece and Prism Piece', () {
      const piece = Piece(PieceShape.l4A, ChromaColor.tide);
      expect(piece.isPrism, isFalse);
      expect(piece.color, ChromaColor.tide);
      const prism = Piece.prism();
      expect(prism.isPrism, isTrue);
      expect(prism.color, isNull);
      expect(prism.shape, PieceShape.mono);
      expect(prism, isNot(const Piece(PieceShape.mono, ChromaColor.ember)));
    });

    test('withShape keeps the color; the Prism Piece cannot change shape', () {
      const piece = Piece(PieceShape.l4A, ChromaColor.tide);
      expect(
        piece.withShape(PieceShape.l4A.rotatedCW),
        const Piece(PieceShape.l4B, ChromaColor.tide),
      );
      expect(
        () => const Piece.prism().withShape(PieceShape.o2),
        throwsStateError,
      );
    });

    test('JSON round-trip', () {
      for (final piece in const [
        Piece(PieceShape.bigCorner5C, ChromaColor.orchid),
        Piece.prism(),
      ]) {
        final json = jsonDecode(jsonEncode(piece.toJson()));
        expect(Piece.fromJson(json as Map<String, Object?>), piece);
      }
    });
  });

  group('Tray', () {
    const a = Piece(PieceShape.i3H, ChromaColor.ember);
    const b = Piece(PieceShape.o2, ChromaColor.verdant);

    test('3 nullable slots addressed by TraySlot', () {
      final tray = Tray([a, null, const Piece.prism()]);
      expect(TraySlot.values, hasLength(GameConfig.traySize));
      expect(tray[TraySlot.left], a);
      expect(tray[TraySlot.middle], isNull);
      expect(tray[TraySlot.right], const Piece.prism());
      expect(tray.occupiedSlots, [TraySlot.left, TraySlot.right]);
      expect(tray.pieces, [a, const Piece.prism()]);
      expect(() => Tray([a, b]), throwsArgumentError);
    });

    test('without / withSlot copy; isEmpty after all placed', () {
      final tray = Tray([a, b, a]);
      final t1 = tray.without(TraySlot.middle);
      expect(tray[TraySlot.middle], b);
      expect(t1[TraySlot.middle], isNull);
      expect(t1.isEmpty, isFalse);
      final t3 = t1.without(TraySlot.left).without(TraySlot.right);
      expect(t3.isEmpty, isTrue);
      expect(t3, Tray.empty());
      expect(t3.withSlot(TraySlot.left, b)[TraySlot.left], b);
      expect(() => tray.slots[0] = null, throwsUnsupportedError);
    });

    test('JSON round-trip', () {
      final tray = Tray([null, b, const Piece.prism()]);
      final json = jsonDecode(jsonEncode(tray.toJson()));
      final back = Tray.fromJson(json as Map<String, Object?>);
      expect(back, tray);
      expect(back.hashCode, tray.hashCode);
    });
  });
}
