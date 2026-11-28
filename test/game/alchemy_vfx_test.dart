import 'package:chromatile/core/core.dart';
import 'package:chromatile/debug/scenes/game_scenes.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/game/vfx/event_player.dart';
import 'package:chromatile/game/vfx/event_timeline.dart';
import 'package:chromatile/game/vfx/hitstop.dart';
import 'package:chromatile/game/vfx/particles.dart';
import 'package:chromatile/services/haptics_service.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../core/engine/engine_test_helpers.dart';

Duration ms(int v) => Duration(milliseconds: v);

/// Three ember blocks (placementId 0) around (1, 1): an ember mono there
/// fuses a Gem at (0, 0) from 2 placements, and clears nothing.
const fusionBoard = '''
  RR......
  R.......
  ........
  ........
  ........
  ........
  ........
  ........
''';

/// The same, but row 1 is full except (1, 1): the new Gem is cleared (and
/// bursts) in the same move.
const fusionClearedBoard = '''
  RR......
  R.AVTOAV
  ........
  ........
  ........
  ........
  ........
  ........
''';

/// Row 7 all tide except (7, 7): a tide mono makes a Prism line.
const prismBoard = '''
  ........
  ........
  ........
  ...A....
  ........
  ........
  ........
  TTTTTTT.
''';

ResolutionResult monoAt(String ascii, ChromaColor color, int row, int col) {
  final (_, result) = play(
    stateOf(
      ascii,
      left: piece(PieceShape.mono, color),
      middle: piece(PieceShape.o2, ChromaColor.orchid),
    ),
    row,
    col,
  );
  expect(result.accepted, isTrue);
  return result;
}

EventPlayer playerFor(HapticsService h, ParticleSystem p) => EventPlayer(
  particles: p,
  layout: () => GameScreenLayout.compute(const Size(360, 800)),
  haptics: h,
);

void main() {
  group('Hitstop (§4.3)', () {
    test('freezes for its length, then returns the rest of the frame', () {
      final h = Hitstop()..trigger(ms(70));
      expect(h.active, isTrue);
      expect(h.scale, 0);
      expect(h.consume(50000), 0);
      expect(h.remaining, ms(20));
      expect(h.consume(30000), 10000);
      expect(h.active, isFalse);
      expect(h.scale, 1);
      expect(h.consume(8000), 8000);
    });

    test('nests: a hitstop during a freeze adds on, up to the cap', () {
      final h = Hitstop()..trigger(ms(40));
      h.consume(20000); // 20 ms frozen, 20 to come
      h.trigger(ms(30)); // nested: 20 + 30 to come (70 in all)
      expect(h.remaining, ms(50));
      expect(h.depth, 2);
      h.trigger(ms(30)); // would be 100 in all: capped at 90 (S24b)
      expect(h.remaining, ms(70));
      expect(h.depth, 3);
      expect(Motion.hitstopCap, ms(90));
      expect(h.consume(200000), 130000);
      expect(h.depth, 0);
      // A new freeze after the last one ended starts its own cap.
      h.trigger(ms(80));
      expect(h.remaining, ms(80));
    });

    test('reset ends a freeze', () {
      final h = Hitstop()..trigger(ms(70));
      h.reset();
      expect(h.active, isFalse);
      expect(h.consume(1000), 1000);
    });
  });

  group('Gem Fusion timeline (§4.3)', () {
    test('slide from landing, then flash, pop, ring and a medium haptic', () {
      final result = monoAt(fusionBoard, ChromaColor.ember, 1, 1);
      expect(result.gemsFused, 1);
      final t = EventTimeline.build(result, before: board(fusionBoard));
      final f = t.fusions.single;
      expect((f.row, f.col, f.color), (0, 0, ChromaColor.ember));
      expect(f.start, Motion.drop);
      expect(f.popStart, Motion.drop + Motion.fusionSlide);
      expect(f.popStart, ms(220));
      expect(f.cleared, isFalse);
      expect(f.variants, hasLength(4));
      expect(f.end, f.popStart + Motion.fusionRing);
      expect(t.end, greaterThanOrEqualTo(f.end));
      expect(t.haptics.map((h) => (h.start, h.kind)), [
        (ms(120), HapticKind.light),
        (ms(220), HapticKind.medium),
      ]);
      // A fusion alone locks nothing, freezes nothing.
      expect(t.lockUntil, Duration.zero);
      expect(t.hitstops, isEmpty);
    });

    test('a Gem cleared in the same move keeps only its flash and ring', () {
      final result = monoAt(fusionClearedBoard, ChromaColor.ember, 1, 1);
      expect(result.gemsFused, 1);
      expect(result.gemsBurst, 1);
      final t = EventTimeline.build(result);
      expect(t.fusions.single.cleared, isTrue);
    });

    test(
      'the crystal hides while the blocks slide, then pops 0.8 → 1.08 → 1',
      () {
        expect(EventPlayer.fusionScaleAt(0), 0.8);
        expect(EventPlayer.fusionScaleAt(1), 1);
        var peak = 0.0;
        for (var i = 0; i <= 1000; i++) {
          final s = EventPlayer.fusionScaleAt(i / 1000);
          if (s > peak) peak = s;
        }
        expect(peak, closeTo(1.08, 0.001));

        final result = monoAt(fusionBoard, ChromaColor.ember, 1, 1);
        final gemId = result.eventsOf<Fused>().single.gemId;
        final player = playerFor(RecordingHaptics(), ParticleSystem())
          ..play(EventTimeline.build(result));
        player.update(0.15); // sliding
        expect(player.gemScale(gemId), 0);
        player.update(0.07); // 220 ms: the pop starts
        expect(player.gemScale(gemId), closeTo(0.8, 1e-9));
        player.update(0.1);
        expect(player.gemScale(gemId), greaterThan(0.8));
        player.update(0.2); // 520 ms: past the 280 ms pop
        expect(player.gemScale(gemId), isNull);
        expect(player.gemScale(gemId + 1), isNull);
      },
    );
  });

  group('Prism Clear timeline (§4.3, §3.7)', () {
    test('hitstop, spectral beam, rainbow shards, sky tint, PRISM ×4', () {
      final result = monoAt(prismBoard, ChromaColor.tide, 7, 7);
      expect(result.prismLines, 1);
      final t = EventTimeline.build(result, prismFactor: 4);
      expect(t.hitstops.single.start, Motion.drop);
      expect(t.hitstops.single.length, ms(50));
      final beam = t.beams.single;
      expect(beam.line.isPrism, isTrue);
      expect(beam.sweep, ms(260));
      expect(t.clears, hasLength(8));
      expect(t.clears.every((c) => c.rainbow), isTrue);
      expect(t.skyTints.single.color, ChromaColor.tide);
      expect(t.skyTints.single.start, Motion.drop);
      expect(t.end, greaterThanOrEqualTo(Motion.drop + Motion.skyPrismTint));
      final text = t.prismTexts.single;
      expect(text.label, 'PRISM ×4');
      expect(text.color, ChromaColor.tide);
      expect((text.row, text.col), (7, 7));
      // §4.8: heavy, not the medium clear haptic.
      expect(t.haptics.map((h) => (h.start, h.kind)), [
        (ms(120), HapticKind.light),
        (ms(120), HapticKind.heavy),
      ]);
      expect(t.texts.single.size, ScoreTextSize.large);
    });

    test('a non-Prism clear has no hitstop, tint or PRISM text', () {
      final result = monoAt(prismBoard, ChromaColor.ember, 7, 7);
      expect(result.linesCleared, 1);
      expect(result.prismLines, 0);
      final t = EventTimeline.build(result);
      expect(t.hitstops, isEmpty);
      expect(t.skyTints, isEmpty);
      expect(t.prismTexts, isEmpty);
      expect(t.clears.any((c) => c.rainbow), isFalse);
      expect(t.beams.single.sweep, Motion.lineBeam);
    });

    test('a non-integer factor prints as is', () {
      const cue = PrismTextCue(
        start: Duration.zero,
        row: 0,
        col: 0,
        color: ChromaColor.amber,
        factor: 4.5,
      );
      expect(cue.label, 'PRISM ×4.5');
    });
  });

  group('EventPlayer with hitstop', () {
    test('the timeline freezes 50 ms at landing; particles keep running', () {
      final h = RecordingHaptics();
      final particles = ParticleSystem();
      final player = playerFor(h, particles);
      final result = monoAt(prismBoard, ChromaColor.tide, 7, 7);
      player.play(EventTimeline.build(result));

      // The whole first frame runs: the timeline stops exactly at landing.
      expect(player.update(0.12), closeTo(0.12, 1e-9));
      expect(player.hitstop.active, isTrue);
      expect(player.isLocked, isTrue);
      // Nothing at landing has fired yet: it fires after the freeze.
      expect(h.played, isEmpty);
      expect(particles.count, 0);

      // A short-lived particle ages through the freeze.
      particles.spawn(
        ParticleKind.spark,
        at: Offset.zero,
        velocity: Offset.zero,
        size: 1,
        life: 0.02,
        color: const Color(0xFFFFFFFF),
      );
      expect(player.update(0.03), 0); // frozen (30 of 50 ms)
      expect(particles.count, 0); // …but the particle lived and died
      expect(player.hitstop.remaining, ms(20));

      // 30 ms more: 20 frozen, then 10 of game time.
      expect(player.update(0.03), closeTo(0.01, 1e-9));
      expect(player.hitstop.active, isFalse);
      expect(h.played, [HapticKind.light, HapticKind.heavy]);
      expect(particles.count, greaterThan(0)); // the center cell shattered
      expect(player.isLocked, isTrue); // the clear (≥ 200 ms) still runs

      // The sky tint rises toward tide, peaks, and is gone after 1.2 s.
      expect(player.skyTint.$1, ChromaColor.tide);
      for (var i = 0; i < 16; i++) {
        player.update(1 / 120);
      }
      expect(player.skyTint.$2, greaterThan(0.9));
      for (var i = 0; i < 150; i++) {
        player.update(1 / 120);
      }
      expect(player.skyTint, (null, 0.0));
    });

    test('a frozen game holds the score count-up; the drag keeps going', () {
      final game = ChromatileGame(
        seed: 1,
        initial: stateOf(
          prismBoard,
          left: piece(PieceShape.mono, ChromaColor.tide),
          middle: piece(PieceShape.o2, ChromaColor.orchid),
        ),
        haptics: RecordingHaptics(enabled: false),
      );
      game.place(TraySlot.left, 7, 7);
      game.advance(0.125); // landing (120 ms) + 5 ms of the freeze
      expect(game.player.hitstop.active, isTrue);
      final shown = game.ticker.value;
      game.advance(0.04); // still frozen (45 of 50 ms)
      expect(game.ticker.value, shown);
      game.advance(0.2);
      expect(game.ticker.value, greaterThan(shown));
    });

    test('restart clears a running freeze', () {
      final player = playerFor(RecordingHaptics(), ParticleSystem())
        ..play(EventTimeline.build(monoAt(prismBoard, ChromaColor.tide, 7, 7)))
        ..update(0.12);
      expect(player.hitstop.active, isTrue);
      player.clear();
      expect(player.hitstop.active, isFalse);
      expect(player.isLocked, isFalse);
    });
  });

  group('S19 scene presets', () {
    test('gem_fusion fuses one Gem and clears nothing', () {
      final (_, r) = GameEngine().place(gemFusionState(), TraySlot.left, 4, 3);
      expect(r.gemsFused, 1);
      expect(r.eventsOf<Fused>().single.color, ChromaColor.verdant);
      expect(r.linesCleared, 0);
    });

    test('prism_clear makes exactly one tide Prism line', () {
      final (_, r) = GameEngine().place(prismClearState(), TraySlot.left, 2, 3);
      expect(r.linesCleared, 1);
      expect(r.prismLines, 1);
      expect(r.lines.single.dominantColor, ChromaColor.tide);
    });
  });
}
