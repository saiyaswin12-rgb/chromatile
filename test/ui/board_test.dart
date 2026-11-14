import 'dart:ui' as ui;

import 'package:chromatile/core/core.dart';
import 'package:chromatile/debug/scenes/board_scenes.dart';
import 'package:chromatile/game/board/board_layout.dart';
import 'package:chromatile/game/board/special_cells.dart';
import 'package:chromatile/theme/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BoardLayout (§6.2)', () {
    test('width = screen − 2 × 18 dp, at most 520 dp', () {
      expect(BoardLayout.sizeFor(360), 324);
      expect(BoardLayout.sizeFor(411), 375);
      expect(BoardLayout.sizeFor(1200), Tokens.boardMaxWidth);
    });

    test('8 cells with 4 dp gaps fill the board inside the padding', () {
      final l = BoardLayout.forScreen(360);
      expect(
        l.cell * 8 + 7 * Tokens.cellGap + 2 * BoardLayout.padding,
        closeTo(324, 1e-9),
      );
      expect(l.cellRect(0, 0).topLeft, l.origin);
      expect(
        l.cellRect(7, 7).bottomRight.dx,
        closeTo(324 - BoardLayout.padding, 1e-9),
      );
      expect(
        l.cellRect(0, 1).left - l.cellRect(0, 0).right,
        closeTo(Tokens.cellGap, 1e-9),
      );
    });

    test('cellAt maps points back to cells and gaps to null', () {
      final l = BoardLayout.forScreen(360);
      for (final (r, c) in [(0, 0), (3, 5), (7, 7)]) {
        expect(l.cellAt(l.cellRect(r, c).center), (r, c));
      }
      final gap = Offset(
        l.cellRect(0, 0).right + Tokens.cellGap / 2,
        l.cellRect(0, 0).center.dy,
      );
      expect(l.cellAt(gap), isNull);
      expect(l.cellAt(const Offset(1, 1)), isNull);
      expect(l.cellAt(const Offset(400, 10)), isNull);
    });

    test('a gem covers its 2×2 cells and the gap inside', () {
      final l = BoardLayout.forScreen(360);
      const gem = Gem(id: 1, row: 2, col: 3, color: ChromaColor.tide);
      final rect = l.gemRect(gem);
      expect(rect.topLeft, l.cellRect(2, 3).topLeft);
      expect(rect.bottomRight, l.cellRect(3, 4).bottomRight);
      expect(rect.width, closeTo(2 * l.cell + Tokens.cellGap, 1e-9));
    });
  });

  test(
    'the mid-game board has every color, 2 gems, 3 ice, 2 stone, 1 cracked',
    () {
      final cells = midgameBoard.cells;
      int count(CellKind k) => cells.where((c) => c.kind == k).length;
      expect(count(CellKind.ice), 3);
      expect(count(CellKind.stone), 2);
      expect(count(CellKind.stoneCracked), 1);
      expect(midgameBoard.gems, hasLength(2));
      expect({for (final c in cells) ?c.color}, ChromaColor.values.toSet());
    },
  );

  test('the drag preview completes a purity-7 amber row and hints a Gem', () {
    final p = DragPreviewStaticScene.preview!;
    expect(p.cells, [(7, 4), (7, 5)]);
    expect(p.color, ChromaColor.amber);
    final line = p.lines.single;
    expect((line.axis, line.index), (LineAxis.row, 7));
    expect(line.purity, 7);
    expect(line.dominantColor, ChromaColor.amber);
    expect(line.isPrism, isFalse);
    expect(p.gemHints, [(6, 3)]);
  });

  test(
    'SpecialCellAtlas bakes ice, stone and cracked stone, and draws them',
    () {
      SpecialCellAtlas.clearCache();
      final atlas = SpecialCellAtlas.forCellPx(60);
      expect(atlas.image.width, 60 * SpecialCellAtlas.variants);
      expect(atlas.image.height, 60 * SpecialCellAtlas.kinds.length);
      expect(SpecialCellAtlas.forCellPx(60), same(atlas));
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      atlas.draw(canvas, [
        (CellKind.ice, const Rect.fromLTWH(0, 0, 20, 20), 0),
        (CellKind.stone, const Rect.fromLTWH(24, 0, 20, 20), 1),
        (CellKind.stoneCracked, const Rect.fromLTWH(48, 0, 20, 20), 0),
      ]);
      SpecialCellAtlas.paintIceFog(
        canvas,
        const Rect.fromLTWH(0, 0, 20, 20),
        Duration.zero,
        3,
      );
      recorder.endRecording().dispose();
      expect(SpecialCellAtlas.forCellPx(72), isNot(same(atlas)));
      SpecialCellAtlas.clearCache();
    },
  );
}
