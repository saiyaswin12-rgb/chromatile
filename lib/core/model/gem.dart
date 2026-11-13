import 'cell.dart';
import 'chroma_color.dart';

/// A 2×2 Gem made by Gem Fusion (BUILD_PLAN §2.4 step 4).
///
/// Board cells reference a gem through `Cell.gemId`; `BoardState.gems`
/// derives the `Gem` list from the cells, so the board stays the single
/// source of truth.
final class Gem {
  const Gem({
    required this.id,
    required this.row,
    required this.col,
    required this.color,
  });

  factory Gem.fromJson(Map<String, Object?> json) => Gem(
    id: json['id']! as int,
    row: json['r']! as int,
    col: json['c']! as int,
    color: ChromaColor.fromName(json['color']! as String),
  );

  /// Side length of a gem's square footprint.
  static const int size = 2;

  final int id;

  /// Top-left row of the 2×2 footprint.
  final int row;

  /// Top-left column of the 2×2 footprint.
  final int col;

  final ChromaColor color;

  /// The 4 board coordinates covered by this gem, row-major.
  List<(int, int)> get cells => [
    for (var dr = 0; dr < size; dr++)
      for (var dc = 0; dc < size; dc++) (row + dr, col + dc),
  ];

  /// A board cell belonging to this gem.
  Cell toCell({int? placementId}) =>
      Cell.gem(color, gemId: id, placementId: placementId);

  Map<String, Object?> toJson() => {
    'id': id,
    'r': row,
    'c': col,
    'color': color.name,
  };

  @override
  bool operator ==(Object other) =>
      other is Gem &&
      other.id == id &&
      other.row == row &&
      other.col == col &&
      other.color == color;

  @override
  int get hashCode => Object.hash(id, row, col, color);

  @override
  String toString() => 'Gem#$id(${color.name} @ $row,$col)';
}
