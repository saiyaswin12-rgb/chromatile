import 'chroma_color.dart';
import 'piece_shape.dart';

/// A piece in the tray: a [PieceShape] in one [ChromaColor] (BUILD_PLAN §2.3),
/// or the colorless 1-cell Prism Piece (§2.6), which takes its color from its
/// row when placed.
final class Piece {
  const Piece(this.shape, ChromaColor this.color) : isPrism = false;

  /// The Prism Piece: a `mono` shape with no color until it is placed.
  const Piece.prism() : shape = PieceShape.mono, color = null, isPrism = true;

  factory Piece.fromJson(Map<String, Object?> json) {
    if (json['prism'] == true) return const Piece.prism();
    return Piece(
      PieceShape.fromId(json['shape']! as String),
      ChromaColor.fromName(json['color']! as String),
    );
  }

  final PieceShape shape;

  /// Null only for the Prism Piece.
  final ChromaColor? color;

  final bool isPrism;

  /// Same color in a different shape (the Rotate power-up, §2.10).
  Piece withShape(PieceShape newShape) {
    if (isPrism) throw StateError('The Prism Piece cannot change shape');
    return Piece(newShape, color!);
  }

  Map<String, Object?> toJson() =>
      isPrism ? {'prism': true} : {'shape': shape.id, 'color': color!.name};

  @override
  bool operator ==(Object other) =>
      other is Piece &&
      other.isPrism == isPrism &&
      identical(other.shape, shape) &&
      other.color == color;

  @override
  int get hashCode => Object.hash(shape.id, color, isPrism);

  @override
  String toString() =>
      isPrism ? 'Piece(prism)' : 'Piece(${shape.id}, ${color!.name})';
}
