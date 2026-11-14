import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../../core/gen/rng.dart';
import '../../core/model/chroma_color.dart';
import '../tokens.dart';

/// One hand-blown variant's shape and imperfections (BUILD_PLAN §3.4), in
/// fractions of the cell size `s`. Generated from a fixed seed per
/// (color, variant), so a variant always looks the same.
@immutable
final class BlockVariant {
  const BlockVariant({
    required this.corners,
    required this.bubbles,
    required this.swirl,
    required this.specularLength,
    required this.specularTiltDegrees,
  });

  /// Deterministic variant [index] of [color] (`Tokens.blockVariants` per
  /// color). The ranges are the §3.4 ones.
  factory BlockVariant.generate(ChromaColor color, int index) {
    final rng = Rng(9100 + color.index * 31 + index * 7);
    double between(double a, double b) => a + (b - a) * rng.nextDouble();
    final corners = [
      for (var i = 0; i < 4; i++)
        between(Tokens.cellRadiusMin, Tokens.cellRadiusMax),
    ];
    final count =
        Tokens.bubblesMin +
        rng.nextInt(Tokens.bubblesMax - Tokens.bubblesMin + 1);
    final bubbles = <(Offset, double)>[];
    while (bubbles.length < count) {
      // Inside the body, away from the edges and the specular band.
      final c = Offset(between(0.22, 0.80), between(0.40, 0.80));
      final r = between(Tokens.bubbleRadiusMin, Tokens.bubbleRadiusMax);
      if (bubbles.every((b) => (b.$1 - c).distance > b.$2 + r + 0.05)) {
        bubbles.add((c, r));
      }
    }
    // A swirl: a cubic curve from one side of the body to another.
    final swirl = [
      Offset(between(0.18, 0.32), between(0.55, 0.85)),
      Offset(between(0.25, 0.60), between(0.20, 0.55)),
      Offset(between(0.45, 0.80), between(0.60, 0.95)),
      Offset(between(0.68, 0.84), between(0.30, 0.60)),
    ];
    return BlockVariant(
      corners: corners,
      bubbles: bubbles,
      swirl: swirl,
      specularLength: 1 + between(-1, 1) * Tokens.specularLengthJitter,
      specularTiltDegrees: between(-1, 1) * Tokens.specularTiltJitterDegrees,
    );
  }

  /// Corner radii: top-left, top-right, bottom-right, bottom-left.
  final List<double> corners;

  /// Air bubbles: centre and radius.
  final List<(Offset, double)> bubbles;

  /// The internal swirl stroke: start, two control points, end.
  final List<Offset> swirl;

  /// Specular capsule length factor (1 ± 10%) and tilt.
  final double specularLength;
  final double specularTiltDegrees;

  /// The block outline in a cell of size [s] at [origin].
  RRect shape(double s, [Offset origin = Offset.zero]) =>
      RRect.fromLTRBAndCorners(
        origin.dx,
        origin.dy,
        origin.dx + s,
        origin.dy + s,
        topLeft: Radius.circular(corners[0] * s),
        topRight: Radius.circular(corners[1] * s),
        bottomRight: Radius.circular(corners[2] * s),
        bottomLeft: Radius.circular(corners[3] * s),
      );
}

/// A block material (BUILD_PLAN §3.4, §3.10). A skin paints one cell in a
/// cell-sized box at the origin; `SkinAtlas` bakes the static layers once.
///
/// Static layers are split in two so neighbouring cast-light pools sit
/// *under* every block (§3.4 "neighbouring pools overlap and mix"): the
/// board draws every [paintUnderLayers] first, then every [paintBodyLayers].
abstract class BlockSkin {
  const BlockSkin();

  /// Stable id (`candyGlass`, …).
  String get id;

  /// The variant parameters for [color] and [variant].
  BlockVariant variant(ChromaColor color, int variant);

  /// Layers under the block: the cast light on the surface and the drop
  /// shadow. May extend `Tokens.atlasPadding · s` beyond the cell.
  void paintUnderLayers(
    Canvas canvas,
    double s,
    ChromaColor color, {
    required int variant,
  });

  /// The block itself (body, inner glow, bevel, specular, imperfections)
  /// and, when [glyph] is true, the colorblind glyph.
  void paintBodyLayers(
    Canvas canvas,
    double s,
    ChromaColor color, {
    required int variant,
    bool glyph = false,
  });

  /// Both static stacks, as the spec's `paintStaticLayers`.
  void paintStaticLayers(
    Canvas canvas,
    double s,
    ChromaColor color, {
    required int variant,
    bool glyph = false,
  }) {
    paintUnderLayers(canvas, s, color, variant: variant);
    paintBodyLayers(canvas, s, color, variant: variant, glyph: glyph);
  }

  /// Live overlay drawn every frame on top of the baked body (Candied
  /// Glass: the caustic shimmer, S10). No-op by default.
  void paintLiveOverlay(
    Canvas canvas,
    Rect cell,
    ChromaColor color,
    Duration time,
  ) {}

  /// The placement-preview ghost (§3.6): the piece's color at
  /// `Tokens.ghostAlpha` with a glow outline whose strength is [pulse] 0–1.
  void paintGhost(Canvas canvas, Rect cell, ChromaColor color, double pulse);

  /// The §3.4 variant of the block at ([row], [col]) placed by
  /// [placementId]: a hash, so a block never changes look while it sits on
  /// the board.
  ///
  /// All intermediate values stay far below 2^53, so the VM (Android) and
  /// dart2js (web) pick the same variant.
  static int variantFor(int row, int col, int placementId) {
    var h =
        (row * 7349 + col * 3121 + (placementId & 0xfffff) * 7919) & 0x7fffffff;
    h ^= h >> 7;
    h = (h * 2654435) & 0x7fffffff;
    h ^= h >> 11;
    return h % Tokens.blockVariants;
  }
}
