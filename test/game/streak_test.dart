import 'dart:ui' show PictureRecorder;

import 'package:chromatile/core/core.dart';
import 'package:chromatile/debug/scenes/game_scenes.dart';
import 'package:chromatile/game/board/board_renderer.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/game/streak/combo_badge.dart';
import 'package:chromatile/game/streak/streak_display.dart';
import 'package:chromatile/game/vfx/event_player.dart';
import 'package:chromatile/game/vfx/event_timeline.dart';
import 'package:chromatile/game/vfx/particles.dart';
import 'package:chromatile/game/vfx/sky/sky_component.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/fake_sensors.dart';
import '../ui/game_screen_test.dart' show pumpGame;
import 'prism_flow_test.dart' show playOn;

double _s(Duration d) => d.inMicroseconds / 1e6;

void main() {
  group('escalation (§4.4 exit criterion: visible at each level)', () {
    test('the rim gold rises at every level up to 5, from 20% to 100%', () {
      final rims = [for (var s = 0; s <= 6; s++) StreakDisplay.lookFor(s).rim];
      expect(rims.first, 0); // Motion.rimStreakFrom: 20% gold
      for (var s = 1; s <= StreakDisplay.rimFullStreak; s++) {
        expect(rims[s], greaterThan(rims[s - 1]), reason: 'streak $s');
      }
      expect(rims[StreakDisplay.rimFullStreak], 1); // 100% gold
      expect(rims[6], 1);
    });

    test('the ember fire starts at streak 4 and grows each level', () {
      for (var s = 0; s < Motion.rimFireStreak; s++) {
        expect(StreakDisplay.lookFor(s).fire, 0, reason: 'streak $s');
      }
      final fires = [
        for (var s = Motion.rimFireStreak; s <= 7; s++)
          StreakDisplay.lookFor(s).fire,
      ];
      expect(fires.first, StreakDisplay.fireStart);
      for (var i = 1; i < fires.length; i++) {
        expect(fires[i], greaterThan(fires[i - 1]));
      }
      expect(fires.last, 1);
    });

    test('the sky warms toward gold from streak 2', () {
      expect(StreakDisplay.lookFor(1).warmth, 0);
      var last = 0.0;
      for (var s = 2; s <= StreakDisplay.rimFullStreak; s++) {
        final w = StreakDisplay.lookFor(s).warmth;
        expect(w, greaterThan(last), reason: 'streak $s');
        last = w;
      }
      expect(last, 1);
    });
  });

  group('StreakDisplay', () {
    test('a rise eases the rim in; the badge punches 1.3 → 1.0 in 180 ms', () {
      final d = StreakDisplay(1);
      expect(d.badge, isNull, reason: 'no badge below streak 2');
      d.change(2);
      expect(d.look.rim, closeTo(StreakDisplay.lookFor(1).rim, 1e-9));
      expect(d.badge!.streak, 2);
      expect(d.badge!.scale, closeTo(Motion.comboPunchFrom, 1e-9));
      d.update(_s(Motion.comboPunch) / 2);
      expect(d.badge!.scale, inExclusiveRange(1, 1.3));
      d.update(_s(Motion.comboPunch) / 2);
      expect(d.badge!.scale, closeTo(Motion.comboPunchTo, 1e-9));
      expect(d.badge!.punch, 0);
      d.update(_s(StreakDisplay.rise));
      expect(d.look.rim, StreakDisplay.lookFor(2).rim);
      expect(d.look.warmth, StreakDisplay.lookFor(2).warmth);
    });

    test('each new level punches again', () {
      final d = StreakDisplay(4)..update(1);
      expect(d.badge!.scale, 1);
      d.change(5);
      expect(d.badge!.streak, 5);
      expect(d.badge!.scale, Motion.comboPunchFrom);
    });

    test('a break cools the rim over 600 ms; the badge cracks and falls', () {
      final d = StreakDisplay(5);
      final hot = d.look;
      expect(hot.fire, greaterThan(0));
      d.change(0);
      expect(d.streak, 0);
      expect(d.badge!.breaking, isTrue);
      expect(d.badge!.streak, 5, reason: 'the broken badge keeps its number');
      d.update(_s(Motion.rimCool) / 2);
      final mid = d.look;
      expect(mid.rim, inExclusiveRange(0, hot.rim));
      expect(mid.fire, inExclusiveRange(0, hot.fire / 2));
      expect(mid.heat, lessThan(1), reason: 'the rim reddens as it cools');
      expect(mid.warmth, inExclusiveRange(0, hot.warmth));
      expect(d.badge!.breakT, closeTo(_s(Motion.rimCool) / 2, 1e-6));
      d.update(_s(Motion.rimCool) / 2 + 0.001);
      expect(d.look.rim, 0);
      expect(d.look.fire, 0);
      expect(d.look.warmth, 0);
      expect(d.badge, isNull);
    });

    test('a streak of 1 breaks without a badge', () {
      final d = StreakDisplay(1)..change(0);
      expect(d.badge, isNull);
    });

    test('jump shows a streak at once (new run, scene)', () {
      final d = StreakDisplay(5)..jump(0);
      expect(d.badge, isNull);
      expect(d.look.rim, 0);
      d.jump(3);
      expect(d.badge!.scale, 1);
      expect(d.look.rim, StreakDisplay.lookFor(3).rim);
    });
  });

  group('StreakCue (EventTimeline)', () {
    test('a clear raises the streak as the move resolves', () {
      final (next, _, t) = playOn(comboState(5), (TraySlot.left, 7, 7));
      expect(next.streak, 5);
      final cue = t.streak!;
      expect((cue.from, cue.to, cue.broken), (4, 5, false));
      expect(cue.start, t.resolveStart);
    });

    test('a first miss changes nothing; a second miss breaks', () {
      final first = lineClearState().copyWith(streak: 3, miss: 0);
      final (_, _, t1) = playOn(first, (TraySlot.left, 0, 4));
      expect(t1.streak, isNull);
      final (_, _, t2) = playOn(streakBreakState(), (TraySlot.left, 0, 4));
      final cue = t2.streak!;
      expect((cue.from, cue.to, cue.broken), (5, 0, true));
      expect(cue.start, Motion.drop, reason: 'as the piece lands');
    });

    test('the player fires the cue on the game clock, after a hitstop', () {
      final (_, _, t) = playOn(meterChargeState(), (TraySlot.left, 2, 3));
      expect(t.hitstops.first.start, t.resolveStart, reason: 'Prism freeze');
      final fired = <StreakCue>[];
      final layout = GameScreenLayout.compute(const Size(360, 800));
      final player =
          EventPlayer(particles: ParticleSystem(), layout: () => layout)
            ..haptics.enabled = false
            ..onStreak = fired.add
            ..play(t);
      player.update(_s(t.resolveStart) + 0.03); // inside the 70 ms freeze
      expect(fired, isEmpty);
      player.update(0.06);
      expect(fired.single.to, 1);
    });
  });

  group('on the game screen', () {
    testWidgets('a clear punches the badge; a break cools the rim and the '
        'sky', (tester) async {
      fakeSensors(tester);
      final game = await pumpGame(tester);
      game.restartFrom(comboState(5));
      await tester.pump(const Duration(milliseconds: 500));
      final badge = game.descendants().whereType<ComboBadgeComponent>().single;
      final sky = game.descendants().whereType<SkyComponent>().single;
      expect(game.streak.streak, 4);
      expect(badge.lastView!.streak, 4);

      expect(game.place(TraySlot.left, 7, 7).linesCleared, 2);
      await tester.pump(const Duration(milliseconds: 16));
      expect(game.streak.streak, 4, reason: 'still landing');
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.streak.streak, 5);
      expect(badge.lastView!.streak, 5);
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.streak.look.fire, StreakDisplay.lookFor(5).fire);
      expect(sky.params.warmth, 1);

      // Two misses: the second breaks the streak.
      game.restartFrom(streakBreakState());
      expect(game.streak.look.warmth, 1);
      expect(game.place(TraySlot.left, 0, 4).accepted, isTrue);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.streak.streak, 0);
      expect(badge.lastView!.breaking, isTrue);
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(badge.lastView, isNull);
      expect(game.streak.look.rim, 0);
      expect(sky.params.warmth, 0);
      expect(tester.takeException(), isNull);
    });

    test('the board renderer accepts the hot and the cooling rim', () {
      final layout = GameScreenLayout.compute(const Size(360, 800));
      final r = BoardRenderer(layout.boardLayout);
      expect(
        () => r.paint(
          Canvas(PictureRecorder()),
          BoardState.empty(),
          time: Duration.zero,
          dpr: 1,
          rimIntensity: 1,
          rimFire: 1,
          rimHeat: 0.3,
        ),
        returnsNormally,
      );
    });
  });

  test('the badge sits above the board corner, clear of the Prism Meter', () {
    final l = GameScreenLayout.compute(const Size(360, 800));
    final c = ComboBadge.centerFor(l);
    expect(c.dy, lessThan(l.board.top));
    expect(c.dx, greaterThan(l.board.center.dx + 2.3 * l.cell));
    expect(c.dx, lessThan(l.board.right));
  });
}
