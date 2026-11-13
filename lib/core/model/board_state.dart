import '../config/game_config.dart';
import 'cell.dart';
import 'chroma_color.dart';
import 'gem.dart';

/// The immutable 8×8 board (BUILD_PLAN §2.1), backed by a flat row-major list
/// of 64 [Cell]s. `(0, 0)` is the top-left corner.
final class BoardState {
  /// A board with every cell `empty`.
  factory BoardState.empty() => _empty;

  /// A board from exactly [GameConfig.cellCount] row-major [cells].
  factory BoardState.fromCells(List<Cell> cells) {
    if (cells.length != GameConfig.cellCount) {
      throw ArgumentError.value(
        cells.length,
        'cells.length',
        'must be ${GameConfig.cellCount}',
      );
    }
    return BoardState._(List<Cell>.unmodifiable(cells));
  }

  /// Rebuilds a board from [toJson] output.
  factory BoardState.fromJson(Map<String, Object?> json) {
    final raw = json['cells']! as List<Object?>;
    return BoardState.fromCells([
      for (final cell in raw) Cell.fromJson(cell! as Map<String, Object?>),
    ]);
  }

  /// Parses the [toAscii] format (whitespace is ignored, so rows may be
  /// indented or space-separated). Debug and test helper.
  ///
  /// Blocks get [placementId] (Journey presets use 0, §2.1). Lower-case color
  /// letters are gems: they must form non-overlapping 2×2 squares of one
  /// letter, which get ids `firstGemId, firstGemId + 1, …` in row-major order
  /// of their top-left cells.
  factory BoardState.fromAscii(
    String ascii, {
    int placementId = 0,
    int firstGemId = 1,
  }) {
    final chars = ascii.replaceAll(RegExp(r'\s'), '').split('');
    if (chars.length != GameConfig.cellCount) {
      throw FormatException(
        'Expected ${GameConfig.cellCount} cell characters, got ${chars.length}',
        ascii,
      );
    }
    const n = GameConfig.boardSize;
    final cells = List<Cell?>.filled(GameConfig.cellCount, null);
    var nextGemId = firstGemId;
    for (var i = 0; i < chars.length; i++) {
      if (cells[i] != null) continue;
      final ch = chars[i];
      final color = ChromaColor.fromAsciiLetter(ch);
      if (color != null && ch == ch.toLowerCase()) {
        final r = i ~/ n;
        final c = i % n;
        final square = [i, i + 1, i + n, i + n + 1];
        final fits =
            r < n - 1 &&
            c < n - 1 &&
            square.every((j) => chars[j] == ch && cells[j] == null);
        if (!fits) {
          throw FormatException('Gem "$ch" at ($r, $c) is not a 2×2', ascii);
        }
        final gem = Gem(id: nextGemId++, row: r, col: c, color: color);
        for (final j in square) {
          cells[j] = gem.toCell(placementId: placementId);
        }
        continue;
      }
      cells[i] = switch (ch) {
        '.' => const Cell.empty(),
        'I' => const Cell.ice(),
        'S' => const Cell.stone(),
        's' => const Cell.stoneCracked(),
        _ when color != null => Cell.block(color, placementId: placementId),
        _ => throw FormatException('Unknown cell character "$ch"', ascii),
      };
    }
    return BoardState.fromCells(cells.cast<Cell>());
  }

  BoardState._(this.cells);

  static final BoardState _empty = BoardState._(
    List<Cell>.unmodifiable(
      List<Cell>.filled(GameConfig.cellCount, const Cell.empty()),
    ),
  );

  /// Side length (8).
  static const int size = GameConfig.boardSize;

  /// All 64 cells, row-major. Unmodifiable.
  final List<Cell> cells;

  /// True when ([row], [col]) lies on the board.
  static bool inBounds(int row, int col) =>
      row >= 0 && row < size && col >= 0 && col < size;

  /// Flat index of ([row], [col]).
  static int indexOf(int row, int col) {
    if (!inBounds(row, col)) {
      throw RangeError('($row, $col) is outside the ${size}x$size board');
    }
    return row * size + col;
  }

  Cell cellAt(int row, int col) => cells[indexOf(row, col)];

  /// Copy with one cell replaced.
  BoardState withCell(int row, int col, Cell cell) =>
      withCells({(row, col): cell});

  /// Copy with every `(row, col)` in [updates] replaced (batch update).
  BoardState withCells(Map<(int, int), Cell> updates) {
    if (updates.isEmpty) return this;
    final next = List<Cell>.of(cells);
    updates.forEach((pos, cell) => next[indexOf(pos.$1, pos.$2)] = cell);
    return BoardState._(List<Cell>.unmodifiable(next));
  }

  /// The 8 cells of row [r], left to right.
  List<Cell> row(int r) {
    RangeError.checkValueInInterval(r, 0, size - 1, 'r');
    return cells.sublist(r * size, (r + 1) * size);
  }

  /// The 8 cells of column [c], top to bottom.
  List<Cell> column(int c) {
    RangeError.checkValueInInterval(c, 0, size - 1, 'c');
    return [for (var r = 0; r < size; r++) cells[r * size + c]];
  }

  /// All rows, top to bottom.
  Iterable<List<Cell>> get rows sync* {
    for (var r = 0; r < size; r++) {
      yield row(r);
    }
  }

  /// All columns, left to right.
  Iterable<List<Cell>> get columns sync* {
    for (var c = 0; c < size; c++) {
      yield column(c);
    }
  }

  /// True when every cell is `empty` (the Pristine check, §2.5).
  bool get isEmpty => cells.every((cell) => cell.isEmpty);

  /// Number of non-empty cells (of any kind).
  int get filledCount => cells.where((cell) => cell.isFilled).length;

  /// How many `block` and `gem` cells have each color. Every color is present
  /// as a key, in enum order.
  Map<ChromaColor, int> get colorCounts {
    final counts = {for (final color in ChromaColor.values) color: 0};
    for (final cell in cells) {
      final color = cell.color;
      if (color != null) counts[color] = counts[color]! + 1;
    }
    return counts;
  }

  /// The gems on the board, derived from the cells' `gemId`s, sorted by id.
  /// A gem's position is the top-left of its cells.
  List<Gem> get gems {
    final byId = <int, Gem>{};
    for (var i = 0; i < cells.length; i++) {
      final cell = cells[i];
      final id = cell.gemId;
      if (id == null) continue;
      final r = i ~/ size;
      final c = i % size;
      final known = byId[id];
      if (known == null) {
        byId[id] = Gem(id: id, row: r, col: c, color: cell.color!);
      } else if (r < known.row || (r == known.row && c < known.col)) {
        byId[id] = Gem(id: id, row: r, col: c, color: known.color);
      }
    }
    return byId.values.toList()..sort((a, b) => a.id.compareTo(b.id));
  }

  /// `{"cells": [...]}` with 64 compact cell objects, row-major.
  Map<String, Object?> toJson() => {
    'cells': [for (final cell in cells) cell.toJson()],
  };

  /// 8 lines of 8 characters, joined by `\n` (see `Cell.asciiChar`).
  String toAscii() =>
      [for (final r in rows) r.map((cell) => cell.asciiChar).join()].join('\n');

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! BoardState) return false;
    for (var i = 0; i < cells.length; i++) {
      if (cells[i] != other.cells[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(cells);

  @override
  String toString() => 'BoardState(\n${toAscii()}\n)';
}
