import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../../core/config/game_config.dart';
import '../../core/model/gem.dart';
import '../../theme/tokens.dart';

/// Where everything on the board goes (BUILD_PLAN §6.2, §3.4): the board
/// is the screen width minus `Tokens.boardMargin` on each side, at most
/// `Tokens.boardMaxWidth`, and the cells fill it with `Tokens.cellGap`
/// between them inside a [padding] border.
@immutable
final class BoardLayout {
  const BoardLayout._(this.size, this.cell);

  /// The board for a screen [screenWidth] dp wide.
  factory BoardLayout.forScreen(double screenWidth) =>
      BoardLayout.ofSize(sizeFor(screenWidth));

  /// A board [size] dp square.
  factory BoardLayout.ofSize(double size) {
    const n = GameConfig.boardSize;
    final cell = (size - 2 * padding - (n - 1) * Tokens.cellGap) / n;
    return BoardLayout._(size, cell);
  }

  /// Slab border between the rim and the outer cells, dp. Not a spec value
  /// (D040).
  static const double padding = 10;

  /// The board width for a screen [screenWidth] dp wide (§6.2).
  static double sizeFor(double screenWidth) =>
      (screenWidth - 2 * Tokens.boardMargin).clamp(0, Tokens.boardMaxWidth);

  /// The board's side, dp.
  final double size;

  /// A cell's side, dp.
  final double cell;

  /// Distance between neighbouring cell origins.
  double get pitch => cell + Tokens.cellGap;

  /// The top-left of cell (0, 0) inside the board.
  Offset get origin => const Offset(padding, padding);

  /// The board's own rectangle (origin at its top-left).
  Rect get bounds => Rect.fromLTWH(0, 0, size, size);

  /// Cell ([row], [col]).
  Rect cellRect(int row, int col) =>
      Rect.fromLTWH(padding + col * pitch, padding + row * pitch, cell, cell);

  /// A gem's 2×2 footprint, including the gap inside it.
  Rect gemRect(Gem gem) => gemRectAt(gem.row, gem.col);

  /// The 2×2 footprint whose top-left cell is ([row], [col]).
  Rect gemRectAt(int row, int col) => Rect.fromPoints(
    cellRect(row, col).topLeft,
    cellRect(row + Gem.size - 1, col + Gem.size - 1).bottomRight,
  );

  /// The cell under [point] (board coordinates), or null between cells or
  /// outside the board.
  (int, int)? cellAt(Offset point) {
    final local = point - origin;
    if (local.dx < 0 || local.dy < 0) return null;
    final col = (local.dx / pitch).floor();
    final row = (local.dy / pitch).floor();
    if (row >= GameConfig.boardSize || col >= GameConfig.boardSize) return null;
    final inCell = Offset(local.dx - col * pitch, local.dy - row * pitch);
    if (inCell.dx > cell || inCell.dy > cell) return null;
    return (row, col);
  }

  @override
  bool operator ==(Object other) => other is BoardLayout && other.size == size;

  @override
  int get hashCode => size.hashCode;
}
