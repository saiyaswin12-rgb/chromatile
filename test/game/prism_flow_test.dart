import 'package:chromatile/core/core.dart';
import 'package:chromatile/debug/scenes/game_scenes.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/game/meter/prism_meter_component.dart';
import 'package:chromatile/game/meter/prism_meter_renderer.dart';
import 'package:chromatile/game/vfx/event_player.dart';
import 'package:chromatile/game/vfx/event_timeline.dart';
import 'package:chromatile/game/vfx/particles.dart';
import 'package:chromatile/services/haptics_service.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/fake_sensors.dart';
import '../ui/game_screen_test.dart' show pumpGame;

Duration ms(int v) => Duration(milliseconds: v);

final GameScreenLayout layout = GameScreenLayout.compute(const Size(360, 800));

/// The timeline the game builds for [move] played on [state].
(GameState, ResolutionResult, EventTimeline) playOn(
  GameState state,
  (TraySlot, int, int) move,
) {
  final engine = GameEngine();
  final (slot, row, col) = move;
  final (next, r) = engine.place(state, slot, row, col);
  if (!r.accepted) throw StateError("preset move rejected: ${r.rejection}");
  final t = EventTimeline.build(
    r,
    before: state.board,
    prismFactor: engine.config.purityFactorFor(GameConfig.boardSize),
    meterBefore: state.meter,
    pendingBefore: state.prismPending,
    bigClearLines: engine.config.bigClearLines,
  );
  return (next, r, t);
}

void main() {
  group('Prism Meter charge (§4.3, meter_charge preset)', () {
    final (next, result, t) = playOn(meterChargeState(), (TraySlot.left, 2, 3));

    test('the Prism line fills the meter and the deal brings the Prism '
        'Piece in slot 3', () {
      expect(result.prismLines, 1);
      final m = result.eventsOf<MeterChanged>().single;
      expect((m.from, m.charge, m.filled), (2, 1, true));
      expect(next.prismPending, isFalse);
      expect(next.tray.pieces[2].isPrism, isTrue);
    });

    test('one spark from the Prism line to the 3rd facet, 420 ms', () {
      final m = t.meter!;
      expect(m.facetsBefore, 2);
      expect(m.filled, isTrue);
      final s = m.sparks.single;
      expect(s.facet, 2);
      expect(s.source, (4.0, 3.5)); // row 4's middle
      expect(s.color, ChromaColor.tide);
      expect(s.start, t.resolveStart + Motion.meterSparkLaunch);
      expect(s.arrive - s.start, Motion.meterSpark);
      expect(m.fullAt, s.arrive);
    });

    test('the full meter holds, discharges, and the piece arrives', () {
      final m = t.meter!;
      expect(m.discharge, m.fullAt! + Motion.meterFullHold);
      expect(m.dischargeSlot, 2);
      final a = t.arrivals.single;
      expect(a.slot, 2);
      expect(a.start, m.discharge! + Motion.meterSpark);
      expect(a.end - a.start, Motion.prismArrival);
      // The Prism Piece doesn't pop in like the other two.
      expect([for (final d in t.deals) d.slot], [0, 1]);
      expect(t.end, greaterThanOrEqualTo(a.end));
      // Nothing about the meter locks the next drop.
      expect(t.lockUntil, lessThan(a.start));
    });

    test('the facets light, glow as charged, then drain', () {
      final m = t.meter!;
      final s = m.sparks.single;
      final before = EventPlayer.meterAt(m, s.arrive - ms(1));
      expect(before.fills, [1.0, 1.0, 0.0]);
      expect(before.charged, 0);
      final ping = EventPlayer.meterAt(m, s.arrive + ms(100));
      expect(ping.fills[2], inExclusiveRange(0, 1));
      expect(ping.pings[2], inExclusiveRange(0, 1));
      final full = EventPlayer.meterAt(m, s.arrive + Motion.meterFacetFill);
      expect(full.fills, [1.0, 1.0, 1.0]);
      expect(full.charged, 1);
      final drained = EventPlayer.meterAt(m, m.discharge! + Motion.meterDrain);
      expect(drained.fills, [0.0, 0.0, 0.0]);
      expect(drained.charged, 0);
    });

    test('the player hides the arriving slot until the arrival ends', () {
      final player = EventPlayer(
        particles: ParticleSystem(),
        layout: () => layout,
        haptics: HapticsService()..enabled = false,
      )..play(t);
      final a = t.arrivals.single;
      // Real time = timeline time + the 70 ms Prism freeze.
      void runTo(Duration tl) {
        const step = 1 / 240;
        final end = (tl + Motion.prismHitstop).inMicroseconds / 1e6;
        for (var s = 0.0; s < end - 1e-9; s += step) {
          player.update(step);
        }
      }

      runTo(a.start + ms(300));
      expect(player.dealScale(2), 0);
      expect(player.dealScale(0), 1);
      runTo(a.end - a.start - ms(300) + ms(20));
      expect(player.dealScale(2), 1);
    });
  });

  group('Prism Piece recolor wave (§2.6, prism_recolor preset)', () {
    final (_, result, t) = playOn(prismRecolorState(), (TraySlot.right, 4, 3));

    test('the row turns tide and becomes a Prism line', () {
      final r = result.eventsOf<Recolored>().single;
      expect(r.color, ChromaColor.tide);
      expect(result.prismLines, 1);
    });

    test('blocks shift outward from the piece, 40 ms per cell', () {
      final r = t.recolor!;
      expect((r.row, r.col, r.color), (4, 3, ChromaColor.tide));
      expect(r.start, Motion.drop);
      expect(
        {for (final c in r.cells) c.col: c.from},
        {
          0: ChromaColor.ember,
          2: ChromaColor.amber,
          4: ChromaColor.verdant,
          6: ChromaColor.orchid,
        },
      );
      expect(r.startFor(2), Motion.drop + Motion.recolorStagger);
      expect(r.startFor(6), Motion.drop + Motion.recolorStagger * 3);
      expect(r.end, r.startFor(6) + Motion.recolorShift);
    });

    test('nothing resolves before the wave is over', () {
      final r = t.recolor!;
      expect(t.resolveStart, r.end);
      expect(t.clears.every((c) => c.start >= r.end), isTrue);
      expect(t.beams.every((b) => b.start == r.end), isTrue);
      expect(t.hitstops.first.start, r.end);
      expect(t.prismTexts.single.start, r.end);
      expect(t.texts.single.start, r.end);
    });
  });

  group('Pristine (§4.3, pristine preset)', () {
    final (next, result, t) = playOn(pristineState(), (TraySlot.middle, 7, 7));

    test('the move empties the board and scores Pristine', () {
      expect(next.board.isEmpty, isTrue);
      expect(
        result.eventsOf<Scored>().single.breakdown.pristine,
        const GameConfig().pristineBonus,
      );
    });

    test('Pristine starts when the last cell has left and lasts 1.2 s', () {
      final p = t.pristines.single;
      expect(p.start, t.lockUntil);
      expect(p.end - p.start, Motion.pristine);
      expect(t.end, p.end);
    });

    test('its slow shockwave runs through the ripple pass', () {
      final player = EventPlayer(
        particles: ParticleSystem(),
        layout: () => layout,
        haptics: HapticsService()..enabled = false,
      )..play(t);
      const step = 1 / 240;
      final mid = (t.pristines.single.start + ms(600)).inMicroseconds / 1e6;
      for (var s = 0.0; s < mid - 1e-9; s += step) {
        player.update(step);
      }
      final d = player.distortion;
      expect(d, isNotNull);
      expect(d!.ripples.single.center, layout.board.center);
    });

    test('no Pristine on a move that leaves blocks', () {
      final (_, _, t) = playOn(meterChargeState(), (TraySlot.left, 2, 3));
      expect(t.pristines, isEmpty);
    });
  });

  group('the whole Prism loop on the game screen (S21 exit criterion)', () {
    testWidgets('charge → arrival → recolor → Prism Clear, frame by frame', (
      tester,
    ) async {
      fakeSensors(tester);
      final game = await pumpGame(tester);
      game.restartFrom(meterChargeState());
      await tester.pump(const Duration(milliseconds: 600));
      final meter = game.descendants().whereType<PrismMeterComponent>().single;
      expect(meter.lastView, MeterView.steady(2));

      // 1. Charge: the Prism line's spark fills the meter; it discharges
      // into the new deal's 3rd slot.
      expect(game.place(TraySlot.left, 2, 3).prismLines, 1);
      final charge = game.lastTimeline!;
      final views = <MeterView>[];
      for (var i = 0; i < 160; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        views.add(meter.lastView!);
      }
      expect(views.any((v) => v.charged == 1), isTrue, reason: 'full');
      expect(views.last, MeterView.steady(0));
      expect(game.state.tray.pieces[2].isPrism, isTrue);
      expect(game.player.dealScale(2), 1);
      expect(charge.arrivals, isNotEmpty);

      // 2. Recolor: the Prism Piece plays its wave before the move
      // resolves; then the loop is back at the start.
      final row = _prismRow(game.state.board);
      final result = game.place(TraySlot.right, row.$1, row.$2);
      expect(result.accepted, isTrue);
      final recolor = game.lastTimeline!;
      expect(recolor.recolor, isNotNull);
      expect(recolor.resolveStart, recolor.recolor!.end);
      for (var i = 0; i < 120; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(tester.takeException(), isNull);
    });
  });
}

/// An empty cell in the row with the most blocks (the Prism Piece's best
/// spot).
(int, int) _prismRow(BoardState board) {
  (int, int)? best;
  var most = -1;
  for (var r = 0; r < 8; r++) {
    var n = 0;
    int? gap;
    for (var c = 0; c < 8; c++) {
      if (board.cellAt(r, c).kind == CellKind.empty) {
        gap ??= c;
      } else {
        n++;
      }
    }
    if (gap != null && n > most) {
      most = n;
      best = (r, gap);
    }
  }
  return best!;
}
