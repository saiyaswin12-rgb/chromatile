import 'package:chromatile/core/core.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/game/vfx/event_player.dart';
import 'package:chromatile/game/vfx/event_timeline.dart';
import 'package:chromatile/game/vfx/particles.dart';
import 'package:chromatile/services/haptics_service.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../core/engine/engine_test_helpers.dart';

Duration ms(int v) => Duration(milliseconds: v);

/// Row 7 and column 7 full except their shared corner: a mono there
/// clears 2 lines.
const twoLines = '''
  .......R
  .......A
  .......V
  .......T
  .......O
  .......R
  .......A
  RAVTORA.
''';

void main() {
  group('EventTimeline.build (§4.1, §4.2, §4.8, §8.4)', () {
    test('a 2-line clear: outward 18 ms stagger from the drop center', () {
      final s = stateOf(
        twoLines,
        left: piece(PieceShape.mono, ChromaColor.ember),
        middle: piece(PieceShape.o2, ChromaColor.tide),
      );
      final (_, result) = play(s, 7, 7);
      expect(result.linesCleared, 2);
      final t = EventTimeline.build(result);

      // The drop center is the mono's cell (7, 7); landing ends at 120 ms.
      final starts = {
        for (final c in t.clears) (c.cell.row, c.cell.col): c.start,
      };
      expect(starts[(7, 7)], ms(120));
      expect(starts[(7, 6)], ms(120 + 18));
      expect(starts[(7, 0)], ms(120 + 18 * 7));
      expect(starts[(0, 7)], ms(120 + 18 * 7));
      expect(starts[(3, 7)], ms(120 + 18 * 4));
      expect(t.clears, hasLength(15));
      expect(t.clears.every((c) => c.wave == 0), isTrue);

      // Two beams at landing, sweeping from the center's index.
      expect(t.beams, hasLength(2));
      expect(t.beams.every((b) => b.start == ms(120) && b.from == 7), isTrue);
      // Shake 3 px for 2 lines; place (light) and clear (medium) haptics.
      expect(t.shakes.single.amplitude, 3);
      expect(t.shakes.single.start, ms(120));
      expect(
        t.haptics.map((h) => (h.start, h.kind)),
        unorderedEquals([
          (ms(120), HapticKind.light),
          (ms(120), HapticKind.medium),
        ]),
      );
      // The placed cell is cleared, so nothing squashes; no deal yet.
      expect(t.squashes, isEmpty);
      expect(t.deals, isEmpty);
      // Drops are locked until the last cell has flashed (a ≥ 200 ms
      // clear; S24b, D058), and the clear is over once it has faded.
      expect(t.lockUntil, ms(120 + 18 * 7 + 40));
      expect(t.clearEnd, ms(120 + 18 * 7 + 40 + 200));
      // The clear empties the board: Pristine (S21) starts once the last
      // cell has left and is the longest part of the move.
      expect(t.pristines.single.start, t.clearEnd);
      expect(t.end, t.clearEnd + Motion.pristine);
    });

    test('a placement without a clear: squash ripple, no lock, no shake', () {
      final s = stateOf(
        '........' * 8,
        left: piece(PieceShape.o2, ChromaColor.amber),
        middle: piece(PieceShape.mono, ChromaColor.tide),
      );
      final (_, result) = play(s, 2, 3);
      final t = EventTimeline.build(result);
      expect(EventTimeline.centerCell(result.eventsOf<Placed>().single.cells), (
        2,
        3,
      ));
      expect(
        {for (final q in t.squashes) (q.row, q.col): q.start},
        {(2, 3): ms(120), (2, 4): ms(132), (3, 3): ms(132), (3, 4): ms(132)},
      );
      expect(t.clears, isEmpty);
      expect(t.shakes, isEmpty);
      expect(t.lockUntil, Duration.zero);
      expect(t.haptics.single.kind, HapticKind.light);
      expect(t.end, ms(132) + Motion.squash);
    });

    test('a fresh deal pops in at 70 ms per slot from landing', () {
      final s = stateOf(
        '........' * 8,
        left: piece(PieceShape.mono, ChromaColor.verdant),
      );
      final (_, result) = play(s, 0, 0);
      expect(result.eventsOf<Dealt>(), hasLength(1));
      final t = EventTimeline.build(result);
      expect(t.deals.map((d) => (d.slot, d.start)), [
        (0, ms(120)),
        (1, ms(190)),
        (2, ms(260)),
      ]);
      expect(t.end, ms(260) + Motion.dealPop);
      final first = EventTimeline.deal(3);
      expect(first.deals.map((d) => d.start), [ms(0), ms(70), ms(140)]);
    });

    test('a rejected move has an empty timeline', () {
      final s = stateOf(
        'R' * 64,
        left: piece(PieceShape.mono, ChromaColor.ember),
      );
      final (_, result) = play(s, 0, 0);
      expect(result.accepted, isFalse);
      final t = EventTimeline.build(result);
      expect(t.end, Duration.zero);
      expect(t.clears, isEmpty);
    });
  });

  group('score feedback (§4.5)', () {
    GameState rowOf(String row7) => stateOf(
      '${'........' * 7}$row7',
      left: piece(PieceShape.mono, ChromaColor.ember),
      middle: piece(PieceShape.o2, ChromaColor.tide),
    );

    test('purity 7: "7/8" tag, and the odd cell flashes before it clears', () {
      final (_, result) = play(rowOf('RRRRRRT.'), 7, 7);
      expect(result.lines.single.purity, 7);
      final t = EventTimeline.build(result);
      final text = t.texts.single;
      expect(text.points, result.points);
      expect(text.start, ms(120));
      expect((text.row, text.col), (7, 7));
      expect(text.color, ChromaColor.ember);
      expect(text.size, ScoreTextSize.small);
      expect(text.tags.map((g) => (g.purity, g.color)), [
        (7, ChromaColor.ember),
      ]);
      // The tide cell at (7, 6) flashes for 120 ms from landing, then
      // clears (its stagger slot would have been 138 ms).
      expect(t.oddCells.map((o) => (o.row, o.col, o.start)), [(7, 6, ms(120))]);
      final starts = {
        for (final c in t.clears) (c.cell.row, c.cell.col): c.start,
      };
      expect(starts[(7, 6)], ms(120 + 120));
      expect(starts[(7, 5)], ms(120 + 18 * 2));
      expect(t.end, greaterThanOrEqualTo(text.start + Motion.floatFade));
    });

    test('purity 6: a "6/8" tag but no flash; 5 or less: no tag', () {
      final (_, six) = play(rowOf('RRRRRTT.'), 7, 7);
      final t6 = EventTimeline.build(six);
      expect(t6.texts.single.tags.single.purity, 6);
      expect(t6.oddCells, isEmpty);
      final (_, five) = play(rowOf('RRRRTTA.'), 7, 7);
      expect(EventTimeline.build(five).texts.single.tags, isEmpty);
    });

    test('3 sizes: 1 line small, 2 lines medium, a Prism line large', () {
      final s = stateOf(
        twoLines,
        left: piece(PieceShape.mono, ChromaColor.ember),
        middle: piece(PieceShape.o2, ChromaColor.tide),
      );
      final (_, two) = play(s, 7, 7);
      expect(EventTimeline.build(two).texts.single.size, ScoreTextSize.medium);
      final (_, prism) = play(rowOf('RRRRRRR.'), 7, 7);
      expect(prism.prismLines, 1);
      final tp = EventTimeline.build(prism).texts.single;
      expect(tp.size, ScoreTextSize.large);
      expect(tp.tags, isEmpty);
    });

    test('no score text without a clear; NEW BEST runs 1.5 s', () {
      final s = stateOf(
        '........' * 8,
        left: piece(PieceShape.o2, ChromaColor.amber),
      );
      final (_, result) = play(s, 3, 3);
      expect(EventTimeline.build(result).texts, isEmpty);
      final nb = EventTimeline.newBest();
      expect(nb.newBest.single.start, ms(120));
      expect(nb.end, ms(120 + 1500));
    });
  });

  group('EventPlayer', () {
    EventPlayer playerFor(RecordingHaptics h, ParticleSystem p) => EventPlayer(
      particles: p,
      layout: () => GameScreenLayout.compute(const Size(360, 800)),
      haptics: h,
    );

    test('fires haptics and shards on time and respects the lock', () {
      final h = RecordingHaptics();
      final particles = ParticleSystem();
      final player = playerFor(h, particles);
      final s = stateOf(
        twoLines,
        left: piece(PieceShape.mono, ChromaColor.ember),
        middle: piece(PieceShape.o2, ChromaColor.tide),
      );
      final (_, result) = play(s, 7, 7);
      final t = EventTimeline.build(result);
      player.play(t);
      expect(player.isLocked, isTrue);
      player.update(0.1);
      expect(h.played, isEmpty);
      expect(particles.count, 0);
      player.update(0.03); // 130 ms: landing passed
      expect(h.played, [HapticKind.light, HapticKind.medium]);
      expect(particles.count, greaterThan(0)); // the center cell burst
      // Every cell emits by 252 ms.
      for (var i = 0; i < 20; i++) {
        player.update(1 / 120);
      }
      expect(player.shake, isNot(Offset.zero));
      while (player.isLocked) {
        player.update(1 / 120);
      }
      expect(player.active, 1); // shards still flying
      for (var i = 0; i < 200; i++) {
        player.update(1 / 60);
      }
      expect(player.active, 0);
      expect(particles.count, 0);
      expect(particles.peak, lessThanOrEqualTo(ParticleSystem.maxParticles));
      // 15 cells × (6–10 shards + 4 sparks).
      expect(particles.peak, greaterThanOrEqualTo(15 * 10));
    });

    test('haptics stay silent when switched off', () {
      final h = RecordingHaptics(enabled: false);
      final player = playerFor(h, ParticleSystem());
      final (_, result) = play(
        stateOf(
          '........' * 8,
          left: piece(PieceShape.mono, ChromaColor.amber),
        ),
        0,
        0,
      );
      player
        ..play(EventTimeline.build(result))
        ..update(0.5);
      expect(h.played, isEmpty);
    });

    test('squash keys 1 → 0.88 → 1.06 → 1 and the deal pop-in', () {
      expect(EventPlayer.squashAt(0), 1);
      expect(EventPlayer.squashAt(1 / 3), closeTo(0.88, 1e-9));
      expect(EventPlayer.squashAt(2 / 3), closeTo(1.06, 1e-9));
      expect(EventPlayer.squashAt(1), 1);
      final player = playerFor(RecordingHaptics(), ParticleSystem())
        ..play(EventTimeline.deal(3));
      expect(player.dealScale(0), 0);
      player.update(0.38);
      expect(player.dealScale(0), 1);
      expect(player.dealScale(2), inExclusiveRange(0, 1.5));
      expect(player.dealScale(1), isNot(0));
    });
  });

  group('ParticleSystem (§4.9)', () {
    test('never holds more than 400; the oldest is replaced', () {
      final p = ParticleSystem();
      for (var i = 0; i < 100; i++) {
        p.burstCell(
          Offset(i.toDouble(), 0),
          30,
          const Color(0xFFFF0000),
          const Color(0xFFFFAA00),
        );
      }
      expect(p.count, ParticleSystem.maxParticles);
      expect(p.peak, ParticleSystem.maxParticles);
    });

    test('shards fall under gravity and die within their life', () {
      final p = ParticleSystem()
        ..spawn(
          ParticleKind.shard,
          at: Offset.zero,
          velocity: Offset.zero,
          size: 4,
          life: 0.6,
          color: const Color(0xFFFFFFFF),
          gravity: Motion.shardGravity,
        );
      p.update(0.5);
      expect(p.count, 1);
      p.update(0.2);
      expect(p.count, 0);
    });
  });
}
