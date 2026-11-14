import '../config/game_config.dart';
import '../model/cell.dart';
import '../model/chroma_color.dart';
import '../model/piece.dart';
import '../model/tray.dart';
import 'score_calculator.dart';

/// One step of a resolved turn (BUILD_PLAN §2.4). `GameEngine.place` emits
/// these in rule order inside a `ResolutionResult`; the VFX layer
/// (`EventPlayer`) plays them back and never re-derives the rules.
///
/// Every event serializes to JSON (with a `type` key) so an event log can be
/// hashed for the determinism check (§8.4).
sealed class GameEvent {
  const GameEvent();

  /// Stable name used as the JSON `type`.
  String get type;

  Map<String, Object?> toJson();

  @override
  String toString() => '$type${toJson()..remove('type')}';
}

/// A board coordinate as JSON (`[row, col]`).
List<int> _pos((int, int) p) => [p.$1, p.$2];

// ── §2.4 steps 1–2 ──────────────────────────────────────────────────────────

/// §2.4 step 2: [piece] from [slot] was written to [cells] as `block`s of
/// [color] stamped with [placementId]. ([row], [col]) is the anchor: the
/// top-left of the shape's bounding box.
final class Placed extends GameEvent {
  const Placed({
    required this.slot,
    required this.piece,
    required this.row,
    required this.col,
    required this.cells,
    required this.color,
    required this.placementId,
  });

  final TraySlot slot;
  final Piece piece;
  final int row;
  final int col;

  /// The board cells written, in the shape's row-major cell order.
  final List<(int, int)> cells;

  /// The color the cells got. For the Prism Piece this is its color after
  /// the step-3 recolor.
  final ChromaColor color;

  final int placementId;

  @override
  String get type => 'placed';

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'slot': slot.name,
    'piece': piece.toJson(),
    'row': row,
    'col': col,
    'cells': [for (final p in cells) _pos(p)],
    'color': color.name,
    'placementId': placementId,
  };
}

// ── §2.4 step 3 ─────────────────────────────────────────────────────────────

/// §2.4 step 3 / §2.6: the Prism Piece took [color] (the majority of [row])
/// and recolored the `block` cells in [cells] (gems keep their color).
final class Recolored extends GameEvent {
  const Recolored({
    required this.row,
    required this.color,
    required this.cells,
  });

  final int row;
  final ChromaColor color;

  /// The cells whose color changed (the Prism cell itself is not listed).
  final List<(int, int)> cells;

  @override
  String get type => 'recolored';

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'row': row,
    'color': color.name,
    'cells': [for (final p in cells) _pos(p)],
  };
}

// ── §2.4 step 4 ─────────────────────────────────────────────────────────────

/// §2.4 step 4: four same-color `block`s from at least 2 placements fused
/// into Gem [gemId] with its top-left at ([row], [col]).
final class Fused extends GameEvent {
  const Fused({
    required this.gemId,
    required this.row,
    required this.col,
    required this.color,
    required this.placementIds,
  });

  final int gemId;
  final int row;
  final int col;
  final ChromaColor color;

  /// The distinct placementIds of the 4 fused cells, ascending.
  final List<int> placementIds;

  /// The 4 cells of the new gem, row-major.
  List<(int, int)> get cells => [
    (row, col),
    (row, col + 1),
    (row + 1, col),
    (row + 1, col + 1),
  ];

  @override
  String get type => 'fused';

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'gemId': gemId,
    'row': row,
    'col': col,
    'color': color.name,
    'placementIds': placementIds,
  };
}

// ── §2.4 steps 5–6 ──────────────────────────────────────────────────────────

/// Whether a [ClearedLine] is a row or a column.
enum LineAxis { row, column }

/// One full line found by §2.4 step 5.
final class ClearedLine {
  const ClearedLine({
    required this.axis,
    required this.index,
    required this.purity,
    required this.dominantColor,
  });

  final LineAxis axis;

  /// Row index (for a row) or column index (for a column), 0–7.
  final int index;

  /// Purity `p`: the largest number of the line's cells sharing one
  /// [ChromaColor] (`block` and `gem` count; ice and stone count for none).
  final int purity;

  /// The color with the most cells (ties broken by enum order); null when
  /// the line holds no colored cell at all.
  final ChromaColor? dominantColor;

  /// A Prism line is exactly a full line with purity 8.
  bool get isPrism => purity == GameConfig.boardSize;

  /// The 8 cells of the line, in reading order.
  List<(int, int)> get cells => [
    for (var i = 0; i < GameConfig.boardSize; i++)
      axis == LineAxis.row ? (index, i) : (i, index),
  ];

  Map<String, Object?> toJson() => {
    'axis': axis.name,
    'index': index,
    'purity': purity,
    'dominant': dominantColor?.name,
    'prism': isPrism,
  };

  @override
  bool operator ==(Object other) =>
      other is ClearedLine &&
      other.axis == axis &&
      other.index == index &&
      other.purity == purity &&
      other.dominantColor == dominantColor;

  @override
  int get hashCode => Object.hash(axis, index, purity, dominantColor);

  @override
  String toString() =>
      'ClearedLine(${axis.name} $index, p=$purity, ${dominantColor?.name})';
}

/// One cell changed by a clear (§2.4 steps 6–7): [before] → [after]. A stone
/// shows as `stone` → `stoneCracked`; everything else ends `empty`.
final class ClearedCell {
  const ClearedCell({
    required this.row,
    required this.col,
    required this.before,
    required this.after,
  });

  final int row;
  final int col;
  final Cell before;
  final Cell after;

  /// True when a `stone` cracked instead of disappearing.
  bool get cracked => before.kind == CellKind.stone;

  /// True when the cell is `empty` after the clear.
  bool get removed => after.isEmpty;

  Map<String, Object?> toJson() => {
    'r': row,
    'c': col,
    'from': before.toJson(),
    'to': after.toJson(),
  };

  @override
  bool operator ==(Object other) =>
      other is ClearedCell &&
      other.row == row &&
      other.col == col &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(row, col, before, after);

  @override
  String toString() =>
      'ClearedCell($row,$col: ${before.kind.name}'
      '→${after.kind.name})';
}

/// §2.4 steps 5–6: every full line of the turn, cleared together. Emitted
/// only when at least one line is full.
final class LinesCleared extends GameEvent {
  const LinesCleared({required this.lines, required this.cells});

  /// Full rows top to bottom, then full columns left to right.
  final List<ClearedLine> lines;

  /// Every cell the lines cleared, each listed once (a cell in a full row
  /// and a full column is cleared once), row-major.
  final List<ClearedCell> cells;

  /// Indices of the full rows.
  List<int> get rows => [
    for (final l in lines)
      if (l.axis == LineAxis.row) l.index,
  ];

  /// Indices of the full columns.
  List<int> get cols => [
    for (final l in lines)
      if (l.axis == LineAxis.column) l.index,
  ];

  /// The Prism lines (purity 8) among [lines].
  List<ClearedLine> get prismLines => [
    for (final l in lines)
      if (l.isPrism) l,
  ];

  @override
  String get type => 'linesCleared';

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'lines': [for (final l in lines) l.toJson()],
    'cells': [for (final c in cells) c.toJson()],
  };
}

// ── §2.4 step 7 ─────────────────────────────────────────────────────────────

/// §2.4 step 7: Gem [gemId] burst at chain [depth] (1 = hit by a cleared
/// line), clearing its 2 rows and 2 columns. [cells] lists the cells this
/// burst changed (cells already cleared this turn are not cleared again).
final class GemBurst extends GameEvent {
  const GemBurst({
    required this.gemId,
    required this.depth,
    required this.row,
    required this.col,
    required this.color,
    required this.cells,
  });

  final int gemId;
  final int depth;

  /// Top-left of the gem.
  final int row;
  final int col;
  final ChromaColor color;
  final List<ClearedCell> cells;

  /// The swept rows (`row`, `row + 1`).
  List<int> get rows => [row, row + 1];

  /// The swept columns (`col`, `col + 1`).
  List<int> get cols => [col, col + 1];

  @override
  String get type => 'gemBurst';

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'gemId': gemId,
    'depth': depth,
    'row': row,
    'col': col,
    'color': color.name,
    'cells': [for (final c in cells) c.toJson()],
  };
}

// ── §2.4 steps 8–12 ─────────────────────────────────────────────────────────

/// §2.4 step 8: the turn scored [points] (§2.5), making the run total
/// [total]. [breakdown] splits the points by source for the score text.
final class Scored extends GameEvent {
  const Scored({required this.breakdown, required this.total});

  final ScoreBreakdown breakdown;
  final int total;

  /// The points this turn added.
  int get points => breakdown.total;

  @override
  String get type => 'scored';

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'points': points,
    'total': total,
    'breakdown': breakdown.toJson(),
  };
}

/// §2.4 step 9 / §2.7: the streak or miss counter changed.
final class StreakChanged extends GameEvent {
  const StreakChanged({
    required this.from,
    required this.to,
    required this.miss,
  });

  final int from;
  final int to;

  /// The miss counter after the update.
  final int miss;

  /// True when an active streak was lost this turn.
  bool get broken => from > 0 && to == 0;

  @override
  String get type => 'streakChanged';

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'from': from,
    'to': to,
    'miss': miss,
  };
}

/// §2.4 step 10: the Prism Meter went from [from] to [to] after gaining
/// [charge]; [filled] is true when it reached 3 and set `prismPending`.
final class MeterChanged extends GameEvent {
  const MeterChanged({
    required this.from,
    required this.to,
    required this.charge,
    required this.filled,
  });

  final int from;
  final int to;
  final int charge;
  final bool filled;

  @override
  String get type => 'meterChanged';

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'from': from,
    'to': to,
    'charge': charge,
    'filled': filled,
  };
}

/// §2.4 step 11: a new tray was dealt by `PieceGenerator` (§2.8).
final class Dealt extends GameEvent {
  const Dealt({required this.pieces, this.rerolls = 0});

  /// The 3 dealt pieces in [TraySlot] order (the Prism Piece, if any, is in
  /// the right slot).
  final List<Piece> pieces;

  /// Whole-deal re-rolls the mercy rule used for this deal (for the rules
  /// simulation's re-roll rate, P1.10).
  final int rerolls;

  @override
  String get type => 'dealt';

  @override
  Map<String, Object?> toJson() => {
    'type': type,
    'pieces': [for (final p in pieces) p.toJson()],
    'rerolls': rerolls,
  };
}

/// §2.4 step 12: no remaining tray piece fits anywhere; the run is over.
final class GameOver extends GameEvent {
  const GameOver({required this.finalScore});

  final int finalScore;

  @override
  String get type => 'gameOver';

  @override
  Map<String, Object?> toJson() => {'type': type, 'finalScore': finalScore};
}
