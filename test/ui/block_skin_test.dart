import 'dart:ui' as ui;

import 'package:chromatile/core/model/chroma_color.dart';
import 'package:chromatile/theme/skins/block_skin.dart';
import 'package:chromatile/theme/skins/candy_glass.dart';
import 'package:chromatile/theme/skins/chroma_glyphs.dart';
import 'package:chromatile/theme/skins/skin_atlas.dart';
import 'package:chromatile/theme/tokens.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// A second skin, to check that a skin change invalidates the cache.
final class _FlatSkin extends BlockSkin {
  const _FlatSkin();

  @override
  String get id => 'flat';

  @override
  BlockVariant variant(ChromaColor color, int variant) =>
      BlockVariant.generate(color, variant);

  @override
  void paintUnderLayers(
    Canvas c,
    double s,
    ChromaColor color, {
    required int variant,
  }) {}

  @override
  void paintBodyLayers(
    Canvas c,
    double s,
    ChromaColor color, {
    required int variant,
    bool glyph = false,
  }) => c.drawRect(
    Offset.zero & Size(s, s),
    Paint()..color = Tokens.swatch(color).base,
  );

  @override
  void paintGhost(Canvas c, Rect cell, ChromaColor color, double pulse) {}
}

void main() {
  group('BlockSkin.variantFor (§3.4)', () {
    test('is deterministic and in range', () {
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          for (final id in [0, 1, 37, 99999]) {
            final v = BlockSkin.variantFor(r, c, id);
            expect(v, inInclusiveRange(0, Tokens.blockVariants - 1));
            expect(BlockSkin.variantFor(r, c, id), v);
          }
        }
      }
    });

    test('neighbours of one piece mostly differ, and all variants appear', () {
      final seen = <int>{};
      var sameAsRight = 0;
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final v = BlockSkin.variantFor(r, c, 12);
          seen.add(v);
          if (c < 7 && v == BlockSkin.variantFor(r, c + 1, 12)) sameAsRight++;
        }
      }
      expect(seen, hasLength(Tokens.blockVariants));
      // Pure chance would be 1/4 of 56 pairs = 14.
      expect(sameAsRight, lessThan(24));
    });

    test('stays below 2^53 (same variant on the VM and dart2js)', () {
      // The largest intermediate is h (< 2^31) × 2654435 < 2^53.
      expect((1 << 31) * 2654435, lessThan(9007199254740992));
    });
  });

  group('BlockVariant.generate (§3.4 hand-blown variation)', () {
    test('every value is inside the spec ranges', () {
      for (final color in ChromaColor.values) {
        for (var i = 0; i < Tokens.blockVariants; i++) {
          final v = BlockVariant.generate(color, i);
          for (final r in v.corners) {
            expect(
              r,
              inInclusiveRange(Tokens.cellRadiusMin, Tokens.cellRadiusMax),
            );
          }
          expect(
            v.bubbles.length,
            inInclusiveRange(Tokens.bubblesMin, Tokens.bubblesMax),
          );
          for (final (_, r) in v.bubbles) {
            expect(
              r,
              inInclusiveRange(Tokens.bubbleRadiusMin, Tokens.bubbleRadiusMax),
            );
          }
          expect(
            (v.specularLength - 1).abs(),
            lessThanOrEqualTo(Tokens.specularLengthJitter),
          );
          expect(
            v.specularTiltDegrees.abs(),
            lessThanOrEqualTo(Tokens.specularTiltJitterDegrees),
          );
          expect(v.swirl, hasLength(4));
        }
      }
    });

    test('is reproducible and the 4 variants of a color differ', () {
      for (final color in ChromaColor.values) {
        final a = [for (var i = 0; i < 4; i++) BlockVariant.generate(color, i)];
        final b = [for (var i = 0; i < 4; i++) BlockVariant.generate(color, i)];
        for (var i = 0; i < 4; i++) {
          expect(b[i].corners, a[i].corners);
          expect(b[i].swirl, a[i].swirl);
        }
        expect({for (final v in a) v.corners.join(',')}, hasLength(4));
      }
    });
  });

  test('every color has its own glyph, inside the glyph box', () {
    const size = 30.0;
    final bounds = <String>{};
    for (final color in ChromaColor.values) {
      final b = ChromaGlyphs.pathFor(color, size).getBounds();
      expect(b.isEmpty, isFalse, reason: color.name);
      expect(b.width, lessThanOrEqualTo(size + 0.01), reason: color.name);
      expect(b.height, lessThanOrEqualTo(size + 0.01), reason: color.name);
      bounds.add(
        '${b.width.toStringAsFixed(1)}×${b.height.toStringAsFixed(1)}',
      );
    }
    expect(bounds.length, greaterThanOrEqualTo(4));
  });

  test('CandyGlass paints every layer, glyph and ghost without errors', () {
    const skin = CandyGlass();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final color in ChromaColor.values) {
      for (var v = 0; v < Tokens.blockVariants; v++) {
        skin.paintStaticLayers(canvas, 48, color, variant: v, glyph: true);
      }
      skin.paintGhost(canvas, const Rect.fromLTWH(0, 0, 48, 48), color, 0.5);
    }
    recorder.endRecording().dispose();
  });

  group('SkinAtlas (§3.4 performance rule)', () {
    test('one image holds every color × variant × {under, body}', () {
      final atlas = SkinAtlas.bake(const CandyGlass(), 60);
      final sprite = SkinAtlas.spriteSizeFor(60);
      expect(sprite, (60 * (1 + 2 * Tokens.atlasPadding)).ceil());
      expect(atlas.image.width, sprite * Tokens.blockVariants * 2);
      expect(atlas.image.height, sprite * ChromaColor.values.length);
      final under = atlas.source(ChromaColor.tide, 2, under: true);
      final body = atlas.source(ChromaColor.tide, 2, under: false);
      expect(under.size, Size.square(sprite.toDouble()));
      expect(body.left - under.left, sprite);
      expect(under.top, ChromaColor.tide.index * sprite);
      expect(atlas.bakeTime, greaterThan(Duration.zero));
      atlas.dispose();
    });

    test('draw issues no error for an empty or a mixed list', () {
      final atlas = SkinAtlas.bake(const CandyGlass(), 40);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      atlas.draw(canvas, const []);
      atlas.draw(canvas, [
        const AtlasCell(Rect.fromLTWH(0, 0, 20, 20), ChromaColor.ember, 0),
        const AtlasCell(Rect.fromLTWH(24, 0, 20, 20), ChromaColor.orchid, 3),
      ]);
      recorder.endRecording().dispose();
      atlas.dispose();
    });

    test(
      'the cache reuses, re-bakes on a new size and clears on a skin change',
      () {
        final cache = SkinAtlasCache(capacity: 2);
        final a = cache.get(const CandyGlass(), 40);
        expect(cache.get(const CandyGlass(), 40), same(a));
        final b = cache.get(const CandyGlass(), 50);
        expect(b, isNot(same(a)));
        cache.get(const CandyGlass(), 60); // evicts the 40 px atlas
        expect(cache.atlases.map((x) => x.cellPx), [60, 50]);
        cache.get(const CandyGlass(), 60, glyphs: true); // evicts 50
        expect(cache.atlases.map((x) => x.cellPx), [60, 60]);
        cache.get(const _FlatSkin(), 60);
        expect(cache.atlases.map((x) => x.skin.id), ['flat']);
        cache.clear();
        expect(cache.atlases, isEmpty);
      },
    );
  });
}
