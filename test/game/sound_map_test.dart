// The event → sound mapping (BUILD_PLAN §5, P5.3; SESSIONS S27 step 5):
// every GameEvent type sounds, the streak plays the pentatonic scale, chain
// waves climb by 2 semitones, and the game plays the cues on time.
import 'dart:io';
import 'dart:math' as math;

import 'package:chromatile/core/bot/bot_player.dart';
import 'package:chromatile/core/engine/game_engine.dart';
import 'package:chromatile/core/engine/game_event.dart';
import 'package:chromatile/core/engine/game_state.dart';
import 'package:chromatile/core/engine/resolution_result.dart';
import 'package:chromatile/core/model/tray.dart';
import 'package:chromatile/debug/scenes/game_scenes.dart';
import 'package:chromatile/debug/sound_board.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/game/sound_map.dart';
import 'package:chromatile/game/vfx/event_timeline.dart';
import 'package:chromatile/services/audio/audio_service.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter/painting.dart' show Size;
import 'package:flutter_test/flutter_test.dart';

import '../services/recording_audio.dart';

final testLayout = GameScreenLayout.compute(const Size(360, 800));

(ResolutionResult, EventTimeline) play(
  GameState s,
  TraySlot slot,
  int r,
  int c,
) {
  final (_, result) = GameEngine().place(s, slot, r, c);
  expect(result.accepted, isTrue);
  return (
    result,
    EventTimeline.build(
      result,
      before: s.board,
      meterBefore: s.meter,
      pendingBefore: s.prismPending,
    ),
  );
}

void main() {
  test('every GameEvent type makes a sound somewhere in real play', () {
    // The event types, read from the sealed class's own source.
    final all = RegExp(r'final class (\w+) extends GameEvent')
        .allMatches(File('lib/core/engine/game_event.dart').readAsStringSync())
        .map((m) => m.group(1)!)
        .toSet();
    expect(all.length, 10);
    final heard = <String>{};
    void collect(ResolutionResult r, EventTimeline t) {
      for (final e in r.events) {
        if (SoundMap.forEvent(e, t).isNotEmpty) {
          heard.add(e.runtimeType.toString());
        }
      }
    }

    final (slot, row, col) = gemBurstMove;
    final (r1, t1) = play(gemBurstState(), slot, row, col);
    collect(r1, t1);
    // Scripted Prism Piece recolor and Pristine moves.
    for (final (scene, script) in [
      (prismRecolorState, prismRecolorScript),
      (pristineState, pristineScript),
    ]) {
      final game = ChromatileGame(seed: 1, initial: scene())
        ..applyLayout(testLayout, 1);
      final results = <ResolutionResult>[];
      game.results.listen(results.add);
      script(game, Duration.zero);
      collect(results.last, game.lastTimeline!);
    }
    // Whole bot runs, to the game over.
    final bot = BotPlayer.greedy();
    for (var seed = 1; seed <= 6; seed++) {
      var s = bot.engine.newGame(seed: seed);
      while (!s.isOver) {
        final m = bot.chooseMove(s)!;
        final (next, r) = bot.engine.place(s, m.slot, m.row, m.col);
        collect(
          r,
          EventTimeline.build(
            r,
            before: s.board,
            meterBefore: s.meter,
            pendingBefore: s.prismPending,
          ),
        );
        s = next;
      }
    }
    expect(heard, all);
  });

  test('the streak climbs the C major pentatonic, one step per level', () {
    // Semitones above C5 of each chime file, from its name.
    const semitones = {'c': 0, 'd': 2, 'e': 4, 'g': 7, 'a': 9};
    int pitch(int variant) {
      final note = Sfx.chime.files[variant].split('_').last;
      return semitones[note[0]]! + 12 * (int.parse(note[1]) - 5);
    }

    expect(
      [for (var s = 1; s <= 12; s++) pitch(Sfx.chimeFor(s))],
      [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 21, 21],
    );
    const up = StreakChanged(from: 2, to: 3, miss: 0);
    const t = EventTimeline(
      streak: StreakCue(start: Duration.zero, from: 2, to: 3),
    );
    expect(SoundMap.forEvent(up, t).single.variant, 2);
    // A first miss that keeps the streak is silent.
    const miss = StreakChanged(from: 3, to: 3, miss: 1);
    expect(SoundMap.forEvent(miss, const EventTimeline()), isEmpty);
  });

  test('chain waves play burst files 2 semitones apart, each on its wave', () {
    final recipe = File('tool/audio/recipes/burst.json').readAsStringSync();
    final pitches = {
      for (final m in RegExp(
        r'"name": "(burst\w*)", "pitch": (\d+)',
      ).allMatches(recipe))
        m.group(1)!: int.parse(m.group(2)!),
    };
    expect(
      [for (final f in Sfx.burst.files) pitches[f]],
      [for (var w = 0; w < 5; w++) Motion.chainPitchSemitones * w],
    );
    final (slot, row, col) = gemBurstMove;
    final (r, t) = play(gemBurstState(), slot, row, col);
    final bursts = SoundMap.forMove(r, t).where((c) => c.sfx == Sfx.burst);
    expect([for (final c in bursts) c.variant], [0, 1, 2]);
    expect(
      [for (final c in bursts) c.start],
      [for (final b in t.bursts) b.start],
    );
    for (final (i, b) in t.bursts.indexed) {
      expect(b.pitchSemitones, pitches[Sfx.burst.files[i]]);
    }
  });

  test('clear sounds grow with the line count', () {
    expect(
      [for (var n = 1; n <= 5; n++) Sfx.clearFor(n)],
      [Sfx.clear1, Sfx.clear2, Sfx.clear3, Sfx.clear4, Sfx.clear4],
    );
  });

  test('the game plays a chain on time, freezes included', () {
    final backend = RecordingAudioBackend();
    final game = ChromatileGame(
      seed: 1,
      initial: gemBurstState(),
      audio: AudioService(backend, random: math.Random(1)),
    )..applyLayout(testLayout, 1);
    final (slot, row, col) = gemBurstMove;
    game.place(slot, row, col);
    final expected = SoundBoard.chainCues();
    final heard = <(double, String)>[];
    const dt = 1 / 240;
    for (var i = 0; i < 1200; i++) {
      final n = backend.played.length;
      game.advance(dt);
      for (final p in backend.played.skip(n)) {
        heard.add((i * dt * 1000, p.$1));
      }
    }
    expect(heard.length, expected.length);
    for (final (i, (at, cue)) in expected.indexed) {
      expect(heard[i].$1, closeTo(at.inMilliseconds, 9), reason: '$cue');
      final files = [
        for (var v = 0; v < cue.sfx.files.length; v++) cue.sfx.asset(v),
      ];
      expect(files, contains(heard[i].$2));
    }
    game.audio.dispose();
  });

  test('pickup and danger reach the audio service', () {
    final backend = RecordingAudioBackend();
    final audio = AudioService(backend);
    final game = ChromatileGame(seed: 7, audio: audio)
      ..applyLayout(testLayout, 1);
    final slot = TraySlot.left;
    game.drag.start(1, slot, testLayout.tray.center);
    expect(backend.played.single.$1, Sfx.pickup.asset(0));
    game.drag.end(1);
    expect(backend.played.last.$1, Sfx.invalid.asset(0));
    game.restartFrom(dangerState());
    expect(audio.danger, game.danger.value);
    expect(audio.danger, isTrue);
    audio.dispose();
  });
}
