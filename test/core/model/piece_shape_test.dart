import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

/// Geometric 90° clockwise turn of [shape], normalized to a top-left origin
/// and sorted row-major: (r, c) → (c, height − 1 − r).
String rotateFootprint(PieceShape shape) {
  final turned = [
    for (final o in shape.cells) CellOffset(o.col, shape.height - 1 - o.row),
  ]..sort((a, b) => a.row != b.row ? a.row - b.row : a.col - b.col);
  return turned.map((o) => '${o.row},${o.col}').join(';');
}

void main() {
  group('PieceShape catalog (§2.3)', () {
    test('has 37 shapes: T1 10, T2 20, T3 7', () {
      expect(PieceShape.all, hasLength(37));
      expect(PieceShape.ofTier(PieceTier.t1), hasLength(10));
      expect(PieceShape.ofTier(PieceTier.t2), hasLength(20));
      expect(PieceShape.ofTier(PieceTier.t3), hasLength(7));
    });

    test('contains exactly the §2.3 ids per tier', () {
      List<String> ids(PieceTier t) =>
          PieceShape.ofTier(t).map((s) => s.id).toList();
      expect(ids(PieceTier.t1), [
        'mono', 'dominoH', 'dominoV', 'i3H', 'i3V', //
        'corner3_a', 'corner3_b', 'corner3_c', 'corner3_d', 'o2',
      ]);
      expect(ids(PieceTier.t2), [
        'i4H', 'i4V', //
        'l4_a', 'l4_b', 'l4_c', 'l4_d', 'l4_e', 'l4_f', 'l4_g', 'l4_h',
        't4_a', 't4_b', 't4_c', 't4_d',
        's4H', 's4V', 'z4H', 'z4V', 'rect2x3', 'rect3x2',
      ]);
      expect(ids(PieceTier.t3), [
        'i5H', 'i5V', 'o3', //
        'bigCorner5_a', 'bigCorner5_b', 'bigCorner5_c', 'bigCorner5_d',
      ]);
    });

    test('ids are unique and byId / fromId resolve every shape', () {
      expect(PieceShape.byId, hasLength(PieceShape.all.length));
      for (final shape in PieceShape.all) {
        expect(identical(PieceShape.fromId(shape.id), shape), isTrue);
      }
      expect(() => PieceShape.fromId('nope'), throwsArgumentError);
    });

    test('no two shapes share a footprint', () {
      final footprints = PieceShape.all.map((s) => s.footprint).toSet();
      expect(footprints, hasLength(PieceShape.all.length));
    });

    test('cells are normalized, row-major, unique and match width/height', () {
      for (final s in PieceShape.all) {
        final rows = s.cells.map((o) => o.row);
        final cols = s.cells.map((o) => o.col);
        expect(rows.reduce((a, b) => a < b ? a : b), 0, reason: s.id);
        expect(cols.reduce((a, b) => a < b ? a : b), 0, reason: s.id);
        expect(
          rows.reduce((a, b) => a > b ? a : b) + 1,
          s.height,
          reason: s.id,
        );
        expect(cols.reduce((a, b) => a > b ? a : b) + 1, s.width, reason: s.id);
        expect(s.cells.toSet(), hasLength(s.cellCount), reason: s.id);
        final sorted = [...s.cells]
          ..sort((a, b) => a.row != b.row ? a.row - b.row : a.col - b.col);
        expect(s.cells, sorted, reason: '${s.id} must be row-major');
      }
    });

    test('shapes are 4-connected', () {
      for (final s in PieceShape.all) {
        final cells = s.cells.toSet();
        final seen = <CellOffset>{s.cells.first};
        final queue = [s.cells.first];
        while (queue.isNotEmpty) {
          final o = queue.removeLast();
          for (final n in [
            CellOffset(o.row - 1, o.col),
            CellOffset(o.row + 1, o.col),
            CellOffset(o.row, o.col - 1),
            CellOffset(o.row, o.col + 1),
          ]) {
            if (cells.contains(n) && seen.add(n)) queue.add(n);
          }
        }
        expect(seen, hasLength(cells.length), reason: s.id);
      }
    });

    test('cell counts per family', () {
      const expected = {
        'mono': 1, 'dominoH': 2, 'dominoV': 2, 'i3H': 3, 'i3V': 3, //
        'corner3_a': 3, 'o2': 4, 'i4H': 4, 'l4_a': 4, 't4_a': 4, 's4H': 4,
        'z4H': 4, 'rect2x3': 6, 'rect3x2': 6, 'i5H': 5, 'i5V': 5, 'o3': 9,
        'bigCorner5_a': 5,
      };
      expected.forEach((id, n) {
        expect(PieceShape.fromId(id).cellCount, n, reason: id);
      });
    });

    test('rect2x3 is 2 rows by 3 columns (D011)', () {
      expect(PieceShape.rect2x3.height, 2);
      expect(PieceShape.rect2x3.width, 3);
      expect(PieceShape.rect3x2.height, 3);
      expect(PieceShape.rect3x2.width, 2);
    });

    test(
      'every orientation is present: the catalog is closed under rotation',
      () {
        final footprints = {for (final s in PieceShape.all) s.footprint: s};
        for (final s in PieceShape.all) {
          expect(
            footprints.containsKey(rotateFootprint(s)),
            isTrue,
            reason: '${s.id} turned clockwise is missing from the catalog',
          );
        }
      },
    );

    test('rotatedCW matches the geometric clockwise turn', () {
      for (final s in PieceShape.all) {
        expect(s.rotatedCW.footprint, rotateFootprint(s), reason: s.id);
      }
    });

    test('rotatedCW keeps the tier and cycles back after 4 turns', () {
      for (final s in PieceShape.all) {
        expect(s.rotatedCW.tier, s.tier, reason: s.id);
        final back = s.rotatedCW.rotatedCW.rotatedCW.rotatedCW;
        expect(identical(back, s), isTrue, reason: s.id);
      }
    });

    test('rotation orbit sizes: symmetric 1, lines 2, corners/L/T 4', () {
      int orbit(PieceShape s) {
        var n = 1;
        for (var t = s.rotatedCW; !identical(t, s); t = t.rotatedCW) {
          n++;
        }
        return n;
      }

      expect(orbit(PieceShape.mono), 1);
      expect(orbit(PieceShape.o2), 1);
      expect(orbit(PieceShape.o3), 1);
      expect(orbit(PieceShape.i4H), 2);
      expect(orbit(PieceShape.s4H), 2);
      expect(orbit(PieceShape.rect2x3), 2);
      expect(orbit(PieceShape.corner3A), 4);
      expect(orbit(PieceShape.l4A), 4);
      expect(orbit(PieceShape.l4E), 4);
      expect(orbit(PieceShape.t4A), 4);
      expect(orbit(PieceShape.bigCorner5A), 4);
    });

    test('l4_a..d (L) and l4_e..h (J) are mirror images, not rotations', () {
      final lOrbit = {
        PieceShape.l4A,
        PieceShape.l4A.rotatedCW,
        PieceShape.l4A.rotatedCW.rotatedCW,
        PieceShape.l4A.rotatedCW.rotatedCW.rotatedCW,
      };
      expect(lOrbit.map((s) => s.id), {'l4_a', 'l4_b', 'l4_c', 'l4_d'});
      expect(lOrbit.contains(PieceShape.l4E), isFalse);
    });

    test('JSON is the id', () {
      for (final s in PieceShape.all) {
        expect(identical(PieceShape.fromId(s.toJson()), s), isTrue);
      }
    });
  });
}
