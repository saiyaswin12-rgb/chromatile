import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../core/model/chroma_color.dart';
import '../tokens.dart';
import 'block_skin.dart';

/// One block to draw from a [SkinAtlas]: its cell rectangle (logical px),
/// color and variant (`BlockSkin.variantFor`).
@immutable
final class AtlasCell {
  const AtlasCell(this.rect, this.color, this.variant);

  final Rect rect;
  final ChromaColor color;
  final int variant;
}

/// The pre-baked static layers of one skin at one cell size (BUILD_PLAN
/// §3.4 performance rule, §4.9): every color × variant as an *under* sprite
/// (cast light + drop shadow) and a *body* sprite (layers 2–5, 7), padded by
/// `Tokens.atlasPadding · s` on every side for the cast light, all in one
/// image. Drawing a board is two `drawAtlas` calls: every under sprite,
/// then every body, so neighbouring light pools sit under all blocks.
final class SkinAtlas {
  SkinAtlas._(this.skin, this.cellPx, this.glyphs, this.image, this.bakeTime);

  /// Bakes [skin] for cells of [cellPx] physical pixels.
  factory SkinAtlas.bake(BlockSkin skin, int cellPx, {bool glyphs = false}) {
    final watch = Stopwatch()..start();
    final sprite = spriteSizeFor(cellPx);
    final pad = (sprite - cellPx) / 2;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final color in ChromaColor.values) {
      for (var v = 0; v < Tokens.blockVariants; v++) {
        for (final under in const [true, false]) {
          canvas.save();
          final o = _origin(sprite, color, v, under: under);
          canvas.translate(o.dx + pad, o.dy + pad);
          // Keep each sprite inside its own slot.
          canvas.clipRect(
            Rect.fromLTWH(-pad, -pad, sprite.toDouble(), sprite.toDouble()),
          );
          if (under) {
            skin.paintUnderLayers(canvas, cellPx.toDouble(), color, variant: v);
          } else {
            skin.paintBodyLayers(
              canvas,
              cellPx.toDouble(),
              color,
              variant: v,
              glyph: glyphs,
            );
          }
          canvas.restore();
        }
      }
    }
    final image = recorder.endRecording().toImageSync(
      sprite * Tokens.blockVariants * 2,
      sprite * ChromaColor.values.length,
    );
    watch.stop();
    debugPrint(
      'SkinAtlas baked ${skin.id} at $cellPx px (glyphs $glyphs): '
      '${image.width}×${image.height} in ${watch.elapsedMilliseconds} ms',
    );
    return SkinAtlas._(skin, cellPx, glyphs, image, watch.elapsed);
  }

  final BlockSkin skin;

  /// Physical pixels per cell the sprites were baked at.
  final int cellPx;
  final bool glyphs;
  final ui.Image image;

  /// How long the bake took (logged at bake time).
  final Duration bakeTime;

  /// Sprite side for a cell of [cellPx]: the cell plus the cast-light
  /// padding on both sides.
  static int spriteSizeFor(int cellPx) =>
      (cellPx * (1 + 2 * Tokens.atlasPadding)).ceil();

  int get _sprite => spriteSizeFor(cellPx);

  static Offset _origin(
    int sprite,
    ChromaColor color,
    int variant, {
    required bool under,
  }) => Offset(
    ((variant * 2) + (under ? 0 : 1)) * sprite.toDouble(),
    color.index * sprite.toDouble(),
  );

  /// The source rectangle of a sprite in [image].
  Rect source(ChromaColor color, int variant, {required bool under}) =>
      _origin(_sprite, color, variant, under: under) &
      Size.square(_sprite.toDouble());

  /// Draws [cells] (under layers first, then bodies) with [paint].
  void draw(Canvas canvas, List<AtlasCell> cells, {Paint? paint}) {
    if (cells.isEmpty) return;
    final transforms = <RSTransform>[];
    final rects = <Rect>[];
    final pad = (_sprite - cellPx) / 2;
    for (final under in const [true, false]) {
      transforms.clear();
      rects.clear();
      for (final c in cells) {
        final scale = c.rect.width / cellPx;
        transforms.add(
          RSTransform.fromComponents(
            rotation: 0,
            scale: scale,
            anchorX: 0,
            anchorY: 0,
            translateX: c.rect.left - pad * scale,
            translateY: c.rect.top - pad * scale,
          ),
        );
        rects.add(source(c.color, c.variant, under: under));
      }
      canvas.drawAtlas(
        image,
        transforms,
        rects,
        null,
        null,
        null,
        paint ?? (Paint()..filterQuality = FilterQuality.medium),
      );
    }
  }

  void dispose() => image.dispose();
}

/// Baked atlases by (skin, cell px, glyphs), most recent first. Changing
/// the skin clears the others; a new cell size bakes a new atlas and the
/// least recently used one beyond [capacity] is disposed (§3.4: "baked once
/// per skin change", D038).
final class SkinAtlasCache {
  SkinAtlasCache({this.capacity = 8});

  final int capacity;
  final List<SkinAtlas> _atlases = [];

  /// The shared cache.
  static final SkinAtlasCache instance = SkinAtlasCache();

  /// The atlas for [skin] at [cellPx], baking it on first use.
  SkinAtlas get(BlockSkin skin, int cellPx, {bool glyphs = false}) {
    final i = _atlases.indexWhere(
      (a) => a.skin.id == skin.id && a.cellPx == cellPx && a.glyphs == glyphs,
    );
    if (i >= 0) {
      final hit = _atlases.removeAt(i);
      _atlases.insert(0, hit);
      return hit;
    }
    // A different skin invalidates every other skin's atlases.
    for (final stale in _atlases.where((a) => a.skin.id != skin.id).toList()) {
      stale.dispose();
      _atlases.remove(stale);
    }
    final baked = SkinAtlas.bake(skin, cellPx, glyphs: glyphs);
    _atlases.insert(0, baked);
    while (_atlases.length > capacity) {
      _atlases.removeLast().dispose();
    }
    return baked;
  }

  /// The atlases currently held (most recent first).
  List<SkinAtlas> get atlases => List.unmodifiable(_atlases);

  void clear() {
    for (final a in _atlases) {
      a.dispose();
    }
    _atlases.clear();
  }
}
