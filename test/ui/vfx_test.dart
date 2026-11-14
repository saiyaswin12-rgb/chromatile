import 'dart:ui' as ui;

import 'package:chromatile/core/model/chroma_color.dart';
import 'package:chromatile/game/vfx/caustic_overlay.dart';
import 'package:chromatile/game/vfx/gem_renderer.dart';
import 'package:chromatile/game/vfx/noise_texture.dart';
import 'package:chromatile/game/vfx/prism_piece_renderer.dart';
import 'package:chromatile/game/vfx/shader_pool.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ShaderPool (D039)', () {
    late ui.FragmentProgram program;
    setUpAll(() async {
      program = await ui.FragmentProgram.fromAsset('shaders/gem_sweep.frag');
    });

    test('one instance per key, reused for the same key', () {
      final pool = ShaderPool(program);
      final a = pool.forKey(1);
      final b = pool.forKey(2);
      expect(a, isNot(same(b)));
      expect(pool.forKey(1), same(a));
      expect(pool.size, 2);
    });

    test('drops the least recently used key beyond capacity', () {
      final pool = ShaderPool(program, capacity: 2);
      final a = pool.forKey('a');
      pool.forKey('b');
      pool.forKey('a'); // a is now the most recent
      pool.forKey('c'); // evicts b
      expect(pool.size, 2);
      expect(pool.forKey('a'), same(a));
    });
  });

  group('GemRenderer', () {
    test('the crystal is an octagon filling the 2×2 box', () {
      const rect = Rect.fromLTWH(10, 20, 80, 80);
      final bounds = GemRenderer.outline(rect).getBounds();
      expect(bounds, rect);
      // Chamfered corners: the box corner itself is outside the crystal.
      expect(GemRenderer.outline(rect).contains(const Offset(11, 21)), isFalse);
      expect(GemRenderer.outline(rect).contains(rect.center), isTrue);
    });

    test('phases differ between gems and stay in [0, 1)', () {
      final phases = {
        for (var id = 1; id <= 20; id++) GemRenderer.phaseFor(id),
      };
      expect(phases, hasLength(20));
      for (final p in phases) {
        expect(p, inInclusiveRange(0, 0.999999));
      }
    });
  });

  group('Live renderers load, warm up and paint', () {
    test('every loader returns the same instance on repeat', () async {
      final gem = await GemRenderer.load();
      expect(await GemRenderer.load(), same(gem));
      final prism = await PrismPieceRenderer.load();
      expect(await PrismPieceRenderer.load(), same(prism));
      final caustic = await CausticOverlay.load();
      expect(await CausticOverlay.load(), same(caustic));
      expect(await NoiseTexture.load(), same(await NoiseTexture.load()));
      expect((await NoiseTexture.load()).width, NoiseTexture.size);
    });

    test('paint every color and the low-power switch', () async {
      final gem = await GemRenderer.load();
      final prism = await PrismPieceRenderer.load();
      final caustic = await CausticOverlay.load();
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      for (final color in ChromaColor.values) {
        gem.paint(
          canvas,
          const Rect.fromLTWH(0, 0, 72, 72),
          color,
          time: const Duration(milliseconds: 500),
          gemId: color.index,
        );
      }
      prism.paint(
        canvas,
        const Rect.fromLTWH(0, 0, 40, 40),
        time: Duration.zero,
      );
      final blocks = Path()..addRect(const Rect.fromLTWH(0, 0, 40, 40));
      caustic.paint(
        canvas,
        origin: Offset.zero,
        pitch: 44,
        cell: 40,
        blocks: blocks,
        time: Duration.zero,
      );
      CausticOverlay.lowPower = true;
      addTearDown(() => CausticOverlay.lowPower = false);
      caustic.paint(
        canvas,
        origin: Offset.zero,
        pitch: 44,
        cell: 40,
        blocks: blocks,
        time: Duration.zero,
      );
      recorder.endRecording().dispose();
    });
  });
}
