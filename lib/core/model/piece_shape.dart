/// Difficulty tier of a [PieceShape] (BUILD_PLAN §2.3); the generator picks a
/// tier by the §2.8 weights, then a shape uniformly inside it.
enum PieceTier { t1, t2, t3 }

/// A cell of a [PieceShape], relative to the shape's top-left corner.
final class CellOffset {
  const CellOffset(this.row, this.col);

  final int row;
  final int col;

  @override
  bool operator ==(Object other) =>
      other is CellOffset && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => '($row,$col)';
}

/// One piece shape in one fixed orientation (BUILD_PLAN §2.3). There is no
/// rotation in play, so every orientation is its own shape; [rotatedCW] is
/// only used by the Rotate power-up (§2.10).
///
/// Cells are normalized to a top-left origin (min row 0, min col 0) and
/// listed row-major. Instances are canonical consts, so identity equality is
/// value equality.
final class PieceShape {
  const PieceShape._(this.id, this.tier, this.width, this.height, this.cells);

  /// Looks up a shape by [id]; throws for unknown ids.
  factory PieceShape.fromId(String id) {
    final shape = byId[id];
    if (shape == null) throw ArgumentError.value(id, 'id', 'unknown shape');
    return shape;
  }

  final String id;
  final PieceTier tier;

  /// Number of columns spanned.
  final int width;

  /// Number of rows spanned.
  final int height;

  /// Covered cells relative to the top-left, row-major.
  final List<CellOffset> cells;

  int get cellCount => cells.length;

  /// The same shape turned 90° clockwise (for the Rotate power-up).
  PieceShape get rotatedCW => byId[_rotationCW[id]!]!;

  /// Canonical footprint key, e.g. `0,0;0,1` (used to detect duplicates).
  String get footprint => cells.map((o) => '${o.row},${o.col}').join(';');

  String toJson() => id;

  @override
  String toString() => 'PieceShape($id)';

  // ── T1 easy ──────────────────────────────────────────────────────────────
  /// `#`
  static const mono = PieceShape._('mono', PieceTier.t1, 1, 1, [
    CellOffset(0, 0),
  ]);

  /// `##`
  static const dominoH = PieceShape._('dominoH', PieceTier.t1, 2, 1, [
    CellOffset(0, 0),
    CellOffset(0, 1),
  ]);

  /// `#` over `#`
  static const dominoV = PieceShape._('dominoV', PieceTier.t1, 1, 2, [
    CellOffset(0, 0),
    CellOffset(1, 0),
  ]);

  /// `###`
  static const i3H = PieceShape._('i3H', PieceTier.t1, 3, 1, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
  ]);

  /// Vertical 3-line.
  static const i3V = PieceShape._('i3V', PieceTier.t1, 1, 3, [
    CellOffset(0, 0),
    CellOffset(1, 0),
    CellOffset(2, 0),
  ]);

  /// `##` / `#.` (┌)
  static const corner3A = PieceShape._('corner3_a', PieceTier.t1, 2, 2, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(1, 0),
  ]);

  /// `##` / `.#` (┐)
  static const corner3B = PieceShape._('corner3_b', PieceTier.t1, 2, 2, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(1, 1),
  ]);

  /// `.#` / `##` (┘)
  static const corner3C = PieceShape._('corner3_c', PieceTier.t1, 2, 2, [
    CellOffset(0, 1),
    CellOffset(1, 0),
    CellOffset(1, 1),
  ]);

  /// `#.` / `##` (└)
  static const corner3D = PieceShape._('corner3_d', PieceTier.t1, 2, 2, [
    CellOffset(0, 0),
    CellOffset(1, 0),
    CellOffset(1, 1),
  ]);

  /// 2×2 square.
  static const o2 = PieceShape._('o2', PieceTier.t1, 2, 2, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(1, 0),
    CellOffset(1, 1),
  ]);

  // ── T2 mid ───────────────────────────────────────────────────────────────
  /// `####`
  static const i4H = PieceShape._('i4H', PieceTier.t2, 4, 1, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(0, 3),
  ]);

  /// Vertical 4-line.
  static const i4V = PieceShape._('i4V', PieceTier.t2, 1, 4, [
    CellOffset(0, 0),
    CellOffset(1, 0),
    CellOffset(2, 0),
    CellOffset(3, 0),
  ]);

  /// L: `#.` / `#.` / `##`
  static const l4A = PieceShape._('l4_a', PieceTier.t2, 2, 3, [
    CellOffset(0, 0),
    CellOffset(1, 0),
    CellOffset(2, 0),
    CellOffset(2, 1),
  ]);

  /// L: `###` / `#..`
  static const l4B = PieceShape._('l4_b', PieceTier.t2, 3, 2, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(1, 0),
  ]);

  /// L: `##` / `.#` / `.#`
  static const l4C = PieceShape._('l4_c', PieceTier.t2, 2, 3, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(1, 1),
    CellOffset(2, 1),
  ]);

  /// L: `..#` / `###`
  static const l4D = PieceShape._('l4_d', PieceTier.t2, 3, 2, [
    CellOffset(0, 2),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(1, 2),
  ]);

  /// J: `.#` / `.#` / `##`
  static const l4E = PieceShape._('l4_e', PieceTier.t2, 2, 3, [
    CellOffset(0, 1),
    CellOffset(1, 1),
    CellOffset(2, 0),
    CellOffset(2, 1),
  ]);

  /// J: `#..` / `###`
  static const l4F = PieceShape._('l4_f', PieceTier.t2, 3, 2, [
    CellOffset(0, 0),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(1, 2),
  ]);

  /// J: `##` / `#.` / `#.`
  static const l4G = PieceShape._('l4_g', PieceTier.t2, 2, 3, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(1, 0),
    CellOffset(2, 0),
  ]);

  /// J: `###` / `..#`
  static const l4H = PieceShape._('l4_h', PieceTier.t2, 3, 2, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(1, 2),
  ]);

  /// T pointing down: `###` / `.#.`
  static const t4A = PieceShape._('t4_a', PieceTier.t2, 3, 2, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(1, 1),
  ]);

  /// T pointing left: `.#` / `##` / `.#`
  static const t4B = PieceShape._('t4_b', PieceTier.t2, 2, 3, [
    CellOffset(0, 1),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(2, 1),
  ]);

  /// T pointing up: `.#.` / `###`
  static const t4C = PieceShape._('t4_c', PieceTier.t2, 3, 2, [
    CellOffset(0, 1),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(1, 2),
  ]);

  /// T pointing right: `#.` / `##` / `#.`
  static const t4D = PieceShape._('t4_d', PieceTier.t2, 2, 3, [
    CellOffset(0, 0),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(2, 0),
  ]);

  /// `.##` / `##.`
  static const s4H = PieceShape._('s4H', PieceTier.t2, 3, 2, [
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(1, 0),
    CellOffset(1, 1),
  ]);

  /// `#.` / `##` / `.#`
  static const s4V = PieceShape._('s4V', PieceTier.t2, 2, 3, [
    CellOffset(0, 0),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(2, 1),
  ]);

  /// `##.` / `.##`
  static const z4H = PieceShape._('z4H', PieceTier.t2, 3, 2, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(1, 1),
    CellOffset(1, 2),
  ]);

  /// `.#` / `##` / `#.`
  static const z4V = PieceShape._('z4V', PieceTier.t2, 2, 3, [
    CellOffset(0, 1),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(2, 0),
  ]);

  /// 2 rows × 3 columns (rows×cols naming, DECISIONS D011).
  static const rect2x3 = PieceShape._('rect2x3', PieceTier.t2, 3, 2, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(1, 2),
  ]);

  /// 3 rows × 2 columns.
  static const rect3x2 = PieceShape._('rect3x2', PieceTier.t2, 2, 3, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(2, 0),
    CellOffset(2, 1),
  ]);

  // ── T3 hard ──────────────────────────────────────────────────────────────
  /// `#####`
  static const i5H = PieceShape._('i5H', PieceTier.t3, 5, 1, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(0, 3),
    CellOffset(0, 4),
  ]);

  /// Vertical 5-line.
  static const i5V = PieceShape._('i5V', PieceTier.t3, 1, 5, [
    CellOffset(0, 0),
    CellOffset(1, 0),
    CellOffset(2, 0),
    CellOffset(3, 0),
    CellOffset(4, 0),
  ]);

  /// 3×3 square.
  static const o3 = PieceShape._('o3', PieceTier.t3, 3, 3, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(1, 0),
    CellOffset(1, 1),
    CellOffset(1, 2),
    CellOffset(2, 0),
    CellOffset(2, 1),
    CellOffset(2, 2),
  ]);

  /// `###` / `#..` / `#..` (┌)
  static const bigCorner5A = PieceShape._('bigCorner5_a', PieceTier.t3, 3, 3, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(1, 0),
    CellOffset(2, 0),
  ]);

  /// `###` / `..#` / `..#` (┐)
  static const bigCorner5B = PieceShape._('bigCorner5_b', PieceTier.t3, 3, 3, [
    CellOffset(0, 0),
    CellOffset(0, 1),
    CellOffset(0, 2),
    CellOffset(1, 2),
    CellOffset(2, 2),
  ]);

  /// `..#` / `..#` / `###` (┘)
  static const bigCorner5C = PieceShape._('bigCorner5_c', PieceTier.t3, 3, 3, [
    CellOffset(0, 2),
    CellOffset(1, 2),
    CellOffset(2, 0),
    CellOffset(2, 1),
    CellOffset(2, 2),
  ]);

  /// `#..` / `#..` / `###` (└)
  static const bigCorner5D = PieceShape._('bigCorner5_d', PieceTier.t3, 3, 3, [
    CellOffset(0, 0),
    CellOffset(1, 0),
    CellOffset(2, 0),
    CellOffset(2, 1),
    CellOffset(2, 2),
  ]);

  // ── Catalog ──────────────────────────────────────────────────────────────
  /// Every shape, grouped by tier in §2.3 order.
  static const List<PieceShape> all = [
    mono, dominoH, dominoV, i3H, i3V, //
    corner3A, corner3B, corner3C, corner3D, o2,
    i4H, i4V, l4A, l4B, l4C, l4D, l4E, l4F, l4G, l4H, //
    t4A, t4B, t4C, t4D, s4H, s4V, z4H, z4V, rect2x3, rect3x2,
    i5H, i5V, o3, bigCorner5A, bigCorner5B, bigCorner5C, bigCorner5D,
  ];

  /// Shapes by id.
  static final Map<String, PieceShape> byId = {
    for (final shape in all) shape.id: shape,
  };

  /// The shapes of one [tier], in catalog order.
  static List<PieceShape> ofTier(PieceTier tier) =>
      _byTier[tier] ??= List.unmodifiable(all.where((s) => s.tier == tier));

  static final Map<PieceTier, List<PieceShape>> _byTier = {};

  /// Clockwise rotation, by id (verified against the geometry in tests).
  static const Map<String, String> _rotationCW = {
    'mono': 'mono',
    'dominoH': 'dominoV',
    'dominoV': 'dominoH',
    'i3H': 'i3V',
    'i3V': 'i3H',
    'corner3_a': 'corner3_b',
    'corner3_b': 'corner3_c',
    'corner3_c': 'corner3_d',
    'corner3_d': 'corner3_a',
    'o2': 'o2',
    'i4H': 'i4V',
    'i4V': 'i4H',
    'l4_a': 'l4_b',
    'l4_b': 'l4_c',
    'l4_c': 'l4_d',
    'l4_d': 'l4_a',
    'l4_e': 'l4_f',
    'l4_f': 'l4_g',
    'l4_g': 'l4_h',
    'l4_h': 'l4_e',
    't4_a': 't4_b',
    't4_b': 't4_c',
    't4_c': 't4_d',
    't4_d': 't4_a',
    's4H': 's4V',
    's4V': 's4H',
    'z4H': 'z4V',
    'z4V': 'z4H',
    'rect2x3': 'rect3x2',
    'rect3x2': 'rect2x3',
    'i5H': 'i5V',
    'i5V': 'i5H',
    'o3': 'o3',
    'bigCorner5_a': 'bigCorner5_b',
    'bigCorner5_b': 'bigCorner5_c',
    'bigCorner5_c': 'bigCorner5_d',
    'bigCorner5_d': 'bigCorner5_a',
  };
}
