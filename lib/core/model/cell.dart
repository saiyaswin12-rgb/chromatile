import 'chroma_color.dart';

/// What occupies a board cell (BUILD_PLAN §2.1).
enum CellKind {
  empty,
  block,
  gem,
  ice,
  stone,
  stoneCracked;

  /// `block` and `gem` cells carry a [ChromaColor]; the others never do.
  bool get isColored => this == CellKind.block || this == CellKind.gem;
}

/// One immutable board cell (BUILD_PLAN §2.1).
///
/// - `block`: has a [color] and a [placementId] (the placement that put it
///   there; Journey preset cells use 0).
/// - `gem`: has a [color] and the [gemId] of the `Gem` it belongs to. It keeps
///   the [placementId] of the block it was fused from (used for look variation
///   only; it may be null for gems built from data).
/// - `empty`, `ice`, `stone`, `stoneCracked`: no color, no ids.
final class Cell {
  const Cell.empty()
    : kind = CellKind.empty,
      color = null,
      gemId = null,
      placementId = null;

  const Cell.block(ChromaColor this.color, {required int this.placementId})
    : kind = CellKind.block,
      gemId = null;

  const Cell.gem(
    ChromaColor this.color, {
    required int this.gemId,
    this.placementId,
  }) : kind = CellKind.gem;

  const Cell.ice()
    : kind = CellKind.ice,
      color = null,
      gemId = null,
      placementId = null;

  const Cell.stone()
    : kind = CellKind.stone,
      color = null,
      gemId = null,
      placementId = null;

  const Cell.stoneCracked()
    : kind = CellKind.stoneCracked,
      color = null,
      gemId = null,
      placementId = null;

  /// Rebuilds a cell from [toJson] output.
  factory Cell.fromJson(Map<String, Object?> json) {
    final kind = CellKind.values.byName(json['k']! as String);
    final colorName = json['c'] as String?;
    final color = colorName == null ? null : ChromaColor.fromName(colorName);
    final placementId = json['p'] as int?;
    switch (kind) {
      case CellKind.empty:
        return const Cell.empty();
      case CellKind.block:
        return Cell.block(color!, placementId: placementId!);
      case CellKind.gem:
        return Cell.gem(
          color!,
          gemId: json['g']! as int,
          placementId: placementId,
        );
      case CellKind.ice:
        return const Cell.ice();
      case CellKind.stone:
        return const Cell.stone();
      case CellKind.stoneCracked:
        return const Cell.stoneCracked();
    }
  }

  final CellKind kind;
  final ChromaColor? color;
  final int? gemId;
  final int? placementId;

  bool get isEmpty => kind == CellKind.empty;

  /// True for every kind except `empty` (a line is full when all 8 cells are
  /// non-empty, BUILD_PLAN §2.4 step 5).
  bool get isFilled => kind != CellKind.empty;

  /// Same cell recolored to [newColor]. Only `block` and `gem` cells have a
  /// color; the `placementId` never changes (BUILD_PLAN §2.1).
  Cell recolored(ChromaColor newColor) {
    switch (kind) {
      case CellKind.block:
        return Cell.block(newColor, placementId: placementId!);
      case CellKind.gem:
        return Cell.gem(newColor, gemId: gemId!, placementId: placementId);
      case CellKind.empty:
      case CellKind.ice:
      case CellKind.stone:
      case CellKind.stoneCracked:
        throw StateError('A ${kind.name} cell has no color');
    }
  }

  /// One-character form used by `BoardState.toAscii`: `.` empty, `R/A/V/T/O`
  /// blocks, lower-case for gems, `I` ice, `S` stone, `s` cracked stone.
  String get asciiChar {
    switch (kind) {
      case CellKind.empty:
        return '.';
      case CellKind.block:
        return color!.asciiLetter;
      case CellKind.gem:
        return color!.asciiLetter.toLowerCase();
      case CellKind.ice:
        return 'I';
      case CellKind.stone:
        return 'S';
      case CellKind.stoneCracked:
        return 's';
    }
  }

  /// Compact JSON: `k` kind, `c` color, `g` gemId, `p` placementId (nulls
  /// omitted).
  Map<String, Object?> toJson() => {
    'k': kind.name,
    if (color != null) 'c': color!.name,
    if (gemId != null) 'g': gemId,
    if (placementId != null) 'p': placementId,
  };

  @override
  bool operator ==(Object other) =>
      other is Cell &&
      other.kind == kind &&
      other.color == color &&
      other.gemId == gemId &&
      other.placementId == placementId;

  @override
  int get hashCode => Object.hash(kind, color, gemId, placementId);

  @override
  String toString() {
    final parts = [
      kind.name,
      if (color != null) color!.name,
      if (gemId != null) 'gem#$gemId',
      if (placementId != null) 'p$placementId',
    ];
    return 'Cell(${parts.join(', ')})';
  }
}
