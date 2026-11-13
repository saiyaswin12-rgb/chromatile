import '../model/cell.dart';
import '../model/chroma_color.dart';

/// The Prism Piece recolor rule (BUILD_PLAN §2.6, §2.4 step 3). The piece
/// itself is `Piece.prism()`, a colorless `mono`.
abstract final class PrismPiece {
  /// The color the Prism Piece takes when its row holds no colored cell.
  static const ChromaColor fallbackColor = ChromaColor.ember;

  /// The color a Prism Piece placed in [row] takes: the majority color
  /// among the row's `block` and `gem` cells, ties broken by `ChromaColor`
  /// enum order, or [fallbackColor] when the row has no colored cells.
  static ChromaColor colorFor(List<Cell> row) {
    final counts = List<int>.filled(ChromaColor.values.length, 0);
    for (final cell in row) {
      if (cell.kind.isColored) counts[cell.color!.index]++;
    }
    var best = 0;
    var color = fallbackColor;
    // Strict `>` keeps the earliest color in enum order on a tie.
    for (final c in ChromaColor.values) {
      if (counts[c.index] > best) {
        best = counts[c.index];
        color = c;
      }
    }
    return color;
  }
}
