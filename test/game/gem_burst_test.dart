import 'package:chromatile/core/core.dart';
import 'package:chromatile/debug/scenes/game_scenes.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/game/vfx/event_player.dart';
import 'package:chromatile/game/vfx/event_timeline.dart';
import 'package:chromatile/game/vfx/float_text.dart';
import 'package:chromatile/game/vfx/particles.dart';
import 'package:chromatile/game/vfx/ripple.dart';
import 'package:chromatile/services/haptics_service.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../core/engine/engine_test_helpers.dart';
import '../ui/fake_sensors.dart';
import '../ui/game_screen_test.dart' show pumpGame;

Duration ms(int v) => Duration(milliseconds: v);

/// The `gem_burst` scene's depth-3 chain.
ResolutionResult chain() {
  final (slot, row, col) = gemBurstMove;
  final (_, r) = GameEngine().place(gemBurstState(), slot, row, col);
  expect(r.accepted, isTrue);
  return r;
}

final GameScreenLayout layout = GameScreenLayout.compute(const Size(360, 800));

EventPlayer playerFor(HapticsService h) =>
    EventPlayer(particles: ParticleSystem(), layout: () => layout, haptics: h);

/// Advances [player] by [seconds] of real time in 1/240 s frames.
void run(EventPlayer player, double seconds) {
  const step = 1 / 240;
  for (var s = 0.0; s < seconds - 1e-9; s += step) {
    player.update(step);
  }
}

void main() {
  test(
    'storm_bench preset: a Prism line starts a depth-3 chain at streak 4',
    () {
      final (slot, row, col) = gemBurstMove;
      final before = stormState();
      expect(before.streak, 4);
      final (after, r) = GameEngine().place(before, slot, row, col);
      expect(r.accepted, isTrue);
      expect(r.prismLines, 1);
      expect(r.lines.single.index, 6);
      expect(r.maxChainDepth, 3);
      expect(after.streak, 5);
      final t = EventTimeline.build(r);
      expect(t.prismTexts, isNotEmpty);
      expect(t.bursts.map((b) => b.depth), [1, 2, 3]);
    },
  );

  group('gem_burst preset', () {
    test('one row clears and three gems burst in waves 1, 2, 3', () {
      final r = chain();
      expect(r.linesCleared, 1);
      expect(r.lines.single.index, 6);
      final bursts = r.eventsOf<GemBurst>();
      expect([for (final b in bursts) b.depth], [1, 2, 3]);
      expect(
        [for (final b in bursts) b.color],
        [ChromaColor.orchid, ChromaColor.verdant, ChromaColor.tide],
      );
      expect(r.prismLines, 0);
    });
  });

  group('Gem Burst chain timing (§4.3)', () {
    test('wave k starts k × 80 ms after the sweep reaches the first gem', () {
      final t = EventTimeline.build(chain());
      // Row 6 from the drop center (6, 4): the sweep reaches Gem A at its
      // nearest cell in the row, (6, 1), 3 cells away (S24b, D058: the
      // waves used to wait for the line's farthest cell).
      final hit = Motion.drop + Motion.clearStagger * 3;
      expect(
        [for (final b in t.bursts) b.start],
        [hit + ms(80), hit + ms(160), hit + ms(240)],
      );
      // Each wave starts exactly one chainWaveDelay after the previous.
      for (var i = 1; i < t.bursts.length; i++) {
        expect(
          t.bursts[i].start - t.bursts[i - 1].start,
          Motion.chainWaveDelay,
        );
      }
    });

    test('each wave freezes 50 ms + 10 ms per extra depth, capped', () {
      final t = EventTimeline.build(chain());
      expect(
        [for (final h in t.hitstops) h.start],
        [for (final b in t.bursts) b.start],
      );
      expect([for (final h in t.hitstops) h.length], [ms(50), ms(60), ms(70)]);
      expect(Motion.burstHitstopFor(4), ms(80));
      expect(Motion.burstHitstopFor(5), ms(90));
      expect(Motion.burstHitstopFor(9), ms(90));
    });

    test('a CHAIN ×N callout from wave 2, each replacing the last (S24b)', () {
      final t = EventTimeline.build(chain());
      final [b1, b2, b3] = t.bursts;
      expect(b1.depth, 1);
      // No callout for the first wave: one burst is not a chain yet.
      expect([for (final c in t.chainTexts) c.label], ['CHAIN ×2', 'CHAIN ×3']);
      final [x2, x3] = t.chainTexts;
      // ×2 over Gem B from wave 2 until ×3 takes over at wave 3, over Gem C.
      expect((x2.start, x2.until, x2.row, x2.col), (b2.start, b3.start, 1, 1));
      expect(x2.color, ChromaColor.verdant);
      expect(x2.cut, isTrue);
      expect((x3.start, x3.row, x3.col), (b3.start, 2, 5));
      expect(x3.until, b3.start + Motion.chainText);
      expect(x3.color, ChromaColor.tide);
      expect(x3.cut, isFalse);
      expect(t.end, greaterThanOrEqualTo(x3.until));
      // Bigger at every wave.
      expect(FloatText.chainSize(2), lessThan(FloatText.chainSize(3)));
      expect(FloatText.chainSize(9), 36);
    });

    test('a single burst shows no CHAIN callout', () {
      final (_, r) = play(
        stateOf('''
          ........
          ........
          ........
          ........
          ........
          ........
          tt......
          ttRRRRR.
        ''', left: piece(PieceShape.mono, ChromaColor.ember)),
        7,
        7,
      );
      expect(r.maxChainDepth, 1);
      expect(EventTimeline.build(r).chainTexts, isEmpty);
    });

    test('a heavy haptic per wave and +2 semitones per wave', () {
      final t = EventTimeline.build(chain());
      for (final b in t.bursts) {
        expect(
          t.haptics.where(
            (h) => h.start == b.start && h.kind == HapticKind.heavy,
          ),
          hasLength(1),
        );
      }
      expect([for (final b in t.bursts) b.pitchSemitones], [0, 2, 4]);
    });

    test('a bursting gem\'s cells leave with its burst, as its crystal', () {
      final t = EventTimeline.build(chain());
      final byGem = {for (final b in t.bursts) b.gemId: b};
      final gemCells = t.clears.where((c) => c.gemId != null).toList();
      expect(gemCells, hasLength(12)); // 3 gems × 4 cells
      for (final c in gemCells) {
        final b = byGem[c.gemId]!;
        expect(c.start, b.start);
        expect(c.wave, b.depth);
        expect(c.cell.before.gemId, b.gemId);
      }
      // Every other cell a wave clears starts at or after that wave.
      for (final c in t.clears.where((c) => c.wave > 0)) {
        expect(c.start, greaterThanOrEqualTo(t.bursts[c.wave - 1].start));
      }
    });

    test('the input lock and the end cover the whole chain', () {
      final t = EventTimeline.build(chain());
      final last = t.bursts.last;
      expect(t.lockUntil, greaterThan(last.start));
      expect(t.end, greaterThanOrEqualTo(last.start + Motion.burstRipple));
    });

    test('a gem fused and cleared in one move pops in, then bursts', () {
      // Row 1 full except (1, 1): an ember mono there fuses the 2×2 at
      // (0, 0) and clears row 1, so the new gem bursts.
      final (_, r) = play(
        stateOf('''
          RR......
          R.AVTOAV
          ........
          ........
          ........
          ........
          ........
          ........
        ''', left: piece(PieceShape.mono, ChromaColor.ember)),
        1,
        1,
      );
      final t = EventTimeline.build(r);
      final b = t.bursts.single;
      expect(b.formsAt, Motion.drop + Motion.fusionSlide);
      expect(b.shownFrom, b.formsAt);
      // It bursts one wave delay after it has formed (S24b, D058).
      expect(b.start, b.formsAt! + Motion.chainWaveDelay);
    });
  });

  group('EventPlayer plays the chain (§4.3)', () {
    test('every wave is frozen first, then fires its haptic', () {
      final h = RecordingHaptics();
      final player = playerFor(h)..play(EventTimeline.build(chain()));
      final t = EventTimeline.build(chain());
      // Up to the first wave: landing, line clear, no freeze yet.
      run(player, t.bursts.first.start.inMicroseconds / 1e6);
      expect(player.hitstop.active, isTrue);
      expect(player.isLocked, isTrue);
      expect(h.played.where((k) => k == HapticKind.heavy), isEmpty);
      expect(player.distortion, isNull); // the freeze shows no ripple yet
      // The 50 ms freeze, then the burst.
      run(player, 0.05 + 1 / 240);
      expect(player.hitstop.active, isFalse);
      expect(h.played.where((k) => k == HapticKind.heavy), hasLength(1));
      final d = player.distortion!;
      expect(d.ripples, hasLength(1));
      expect(d.aberration, closeTo(Motion.burstAberration, 0.1));
    });

    test('the chain takes its game time plus every freeze in real time', () {
      final t = EventTimeline.build(chain());
      final player = playerFor(RecordingHaptics(enabled: false))..play(t);
      var real = 0.0;
      var game = 0.0;
      const step = 1 / 240;
      while (player.active > 0 && real < 5) {
        game += player.update(step);
        real += step;
      }
      final freezes = t.hitstops.fold(Duration.zero, (a, h) => a + h.length);
      expect(game, closeTo(t.end.inMicroseconds / 1e6, 0.01));
      expect(real - game, closeTo(freezes.inMicroseconds / 1e6, 0.005));
    });

    test('the ripple grows to 1.5 board widths and the split decays', () {
      final t = EventTimeline.build(chain());
      final player = playerFor(RecordingHaptics(enabled: false))..play(t);
      final first = t.bursts.first;
      run(player, (first.start + first.hitstop).inMicroseconds / 1e6);
      final radii = <double>[];
      final shifts = <double>[];
      for (var i = 0; i < 24; i++) {
        run(player, 0.01);
        final d = player.distortion;
        final r = d?.ripples.firstOrNull;
        if (r != null) radii.add(r.radius);
        shifts.add(d?.aberration ?? 0);
      }
      // Monotonic growth below the 1.5 board-width target while frozen
      // waves pause it (equal steps), never past it.
      for (var i = 1; i < radii.length; i++) {
        expect(radii[i], greaterThanOrEqualTo(radii[i - 1]));
      }
      expect(
        radii.last,
        lessThanOrEqualTo(
          Motion.burstRippleRadiusBoards * layout.board.width + 1e-6,
        ),
      );
      expect(shifts.first, greaterThan(2));
      // Up to 4 ripples at once.
      expect(player.distortion!.ripples.length, lessThanOrEqualTo(4));
      // Long after: nothing distorts.
      run(player, 2);
      expect(player.distortion, isNull);
    });

    test('a ripple reaches its full radius exactly at its end', () {
      final cue = EventTimeline.build(chain()).bursts.first;
      final single = EventTimeline(bursts: [cue], end: cue.end);
      final player = playerFor(RecordingHaptics(enabled: false))..play(single);
      // No hitstop cue in this timeline: game time = real time.
      player.update((cue.start + ms(449)).inMicroseconds / 1e6);
      final r = player.distortion!.ripples.single;
      expect(r.time, closeTo(449 / 450, 0.01));
      expect(
        r.radius,
        closeTo(Motion.burstRippleRadiusBoards * layout.board.width, 0.5),
      );
      expect(player.distortion!.aberration, 0); // decayed after 250 ms
      player.update(0.002);
      expect(player.distortion, isNull);
    });
  });

  group('ChromatileGame draws the chain through the post-process', () {
    testWidgets('frames during the ripple go through GameLayer', (
      tester,
    ) async {
      fakeSensors(tester);
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final game = await pumpGame(tester);
      expect(tester.takeException(), isNull, reason: 'pumpGame');
      game.restartFrom(gemBurstState());
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull, reason: 'restartFrom');
      expect(RippleEffect.instance, isNotNull);
      final before = game.gameLayer.distortedFrames;
      await tester.pump(const Duration(milliseconds: 16));
      expect(game.gameLayer.distortedFrames, before); // nothing distorts
      final (slot, row, col) = gemBurstMove;
      expect(game.place(slot, row, col).gemsBurst, 3);
      final first = EventTimeline.build(chain()).bursts.first;
      game.advance((first.start + first.hitstop).inMicroseconds / 1e6 + 0.05);
      expect(game.player.distortion, isNotNull);
      await tester.pump();
      expect(game.gameLayer.distortedFrames, greaterThan(before));
      expect(tester.takeException(), isNull);
    });
  });
}
