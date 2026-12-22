// Event-to-sound mapping (BUILD_PLAN §5, P5.3; SESSIONS S27 step 5): every
// GameEvent type has a row in SoundMap, every sound it names is placed on
// the move's timeline, the streak plays the C major pentatonic run and the
// chain waves climb 2 semitones each.
import 'dart:io';

import 'package:chromatile/core/core.dart';
import 'package:chromatile/debug/scenes/game_scenes.dart';
import 'package:chromatile/game/vfx/event_timeline.dart';
import 'package:chromatile/services/audio_service.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every accepted move of a few seeded heuristic-bot games.
final List<(GameState, ResolutionResult)> _moves = () {
  final out = <(GameState, ResolutionResult)>[];
  final bot = BotPlayer.heuristic();
  for (var seed = 1; seed <= 6; seed++) {
    final run = bot.play(seed: 2700 + seed, keepStates: true);
    var before = run.initial;
    for (final t in run.turns) {
      out.add((before, t.result));
      before = t.after ?? before;
    }
  }
  return out;
}();

EventTimeline _timeline(GameState before, ResolutionResult r) =>
    EventTimeline.build(
      r,
      before: before.board,
      meterBefore: before.meter,
      pendingBefore: before.prismPending,
    );

void main() {
  group('the sound files', () {
    test('every Sfx variant names a file that ships', () {
      for (final f in Sfx.allFiles) {
        expect(File('assets/audio/sfx/$f').existsSync(), isTrue, reason: f);
      }
      for (final f in [
        MusicTrack.menu.file,
        MusicTrack.game.file,
        MusicTrack.gameFiltered,
      ]) {
        expect(File('assets/audio/music/$f').existsSync(), isTrue, reason: f);
      }
    });

    test('every shipped SFX file is reachable from an Sfx', () {
      final shipped = Directory('assets/audio/sfx')
          .listSync()
          .map((f) => f.uri.pathSegments.last)
          .where((f) => f.endsWith('.wav'))
          .toSet();
      expect(Sfx.allFiles.toSet(), shipped);
    });

    test('every §5 SFX name has an Sfx', () {
      const spec = [
        'pickup', 'place', 'invalid', 'clear1', 'clear2', 'clear3', //
        'clear4', 'prism', 'fuse', 'burst', 'meter', 'prismArrive',
        'pristine', 'newBest', 'gameOver', 'uiTap', 'uiBack', 'purchase',
      ];
      expect(Sfx.values.map((s) => s.name), containsAll(spec));
    });
  });

  group('§5 musical combo', () {
    test('the streak climbs C D E G A C\' D\' … and holds the top note', () {
      expect(PentatonicScale.notes, [
        'c5', 'd5', 'e5', 'g5', 'a5', 'c6', 'd6', 'e6', 'g6', 'a6', //
      ]);
      final names = [
        for (var s = 1; s <= 12; s++)
          PentatonicScale.notes[PentatonicScale.noteFor(s)],
      ];
      expect(names, [
        'c5', 'd5', 'e5', 'g5', 'a5', 'c6', 'd6', 'e6', 'g6', 'a6', 'a6',
        'a6', //
      ]);
      expect(PentatonicScale.noteFor(0), 0);
    });

    test('the notes are the C major pentatonic, rising', () {
      const pentatonic = {0, 2, 4, 7, 9};
      final st = PentatonicScale.semitones;
      expect(st.length, PentatonicScale.notes.length);
      for (var i = 0; i < st.length; i++) {
        expect(pentatonic, contains(st[i] % 12));
        if (i > 0) expect(st[i], greaterThan(st[i - 1]));
        // The name agrees with the pitch: c d e g a, octave 5 then 6.
        final name = PentatonicScale.notes[i];
        expect('cdega'.indexOf(name[0]), [0, 2, 4, 7, 9].indexOf(st[i] % 12));
        expect(int.parse(name[1]), 5 + st[i] ~/ 12);
      }
    });

    test('the chime files follow the scale', () {
      for (var i = 0; i < PentatonicScale.notes.length; i++) {
        expect(Sfx.chime.file(i), 'chime_${PentatonicScale.notes[i]}.wav');
      }
    });

    test('a line clear plays the new streak\'s note', () {
      for (var streak = 1; streak <= 11; streak++) {
        final calls = SoundMap.lineClear(
          lines: 1,
          prism: false,
          streak: streak,
        );
        expect(calls.first.sfx, Sfx.clear1);
        expect(calls.last.sfx, Sfx.chime);
        expect(calls.last.variant, PentatonicScale.noteFor(streak));
      }
      expect(
        SoundMap.lineClear(lines: 2, prism: true, streak: 3).first.sfx,
        Sfx.prism,
      );
      expect(Sfx.clearFor(4), Sfx.clear4);
      expect(Sfx.clearFor(6), Sfx.clear4);
    });
  });

  group('§4.3 chain waves', () {
    test('each wave is pitched 2 semitones above the last', () {
      expect(
        [for (var d = 1; d <= 7; d++) SoundMap.burstWave(d).file],
        [
          'burst.wav', 'burst_up2.wav', 'burst_up4.wav', 'burst_up6.wav', //
          'burst_up8.wav', 'burst_up8.wav', 'burst_up8.wav',
        ],
      );
      for (var v = 0; v < Sfx.burstPitches.length; v++) {
        expect(Sfx.burstPitches[v], 2 * v);
      }
    });

    test('the depth-3 chain plays three bursts at the wave starts', () {
      final (slot, row, col) = gemBurstMove;
      final (_, r) = GameEngine().place(gemBurstState(), slot, row, col);
      final t = EventTimeline.build(r);
      final bursts = t.sounds.where((s) => s.call.sfx == Sfx.burst).toList();
      expect(
        [for (final b in bursts) b.call.file],
        [
          'burst.wav', 'burst_up2.wav', 'burst_up4.wav', //
        ],
      );
      final waveStarts = {for (final b in t.bursts) b.depth: b.start};
      expect(
        [for (final b in bursts) b.start],
        [waveStarts[1], waveStarts[2], waveStarts[3]],
      );
    });
  });

  group('every GameEvent has a sound mapping', () {
    test('the bot games produce every event type', () {
      final types = {
        for (final (_, r) in _moves)
          for (final e in r.events) e.runtimeType,
      };
      expect(
        types,
        containsAll(<Type>[
          Placed,
          Recolored,
          Fused,
          LinesCleared,
          GemBurst,
          Scored,
          StreakChanged,
          MeterChanged,
          Dealt,
          GameOver,
        ]),
      );
    });

    test('each mapped sound is on the move\'s timeline', () {
      var checked = 0;
      for (final (before, r) in _moves) {
        final t = _timeline(before, r);
        final on = t.sounds.map((s) => s.call.sfx).toSet();
        for (final e in r.events) {
          for (final sfx in SoundMap.soundsOf(e)) {
            expect(on, contains(sfx), reason: '$e → $sfx');
            checked++;
          }
        }
        // Nothing plays that no event (or the landing) asked for.
        final asked = {for (final e in r.events) ...SoundMap.soundsOf(e)};
        expect(asked, containsAll(on), reason: '${t.sounds}');
        // Sounds are in start order, inside the timeline.
        for (var i = 1; i < t.sounds.length; i++) {
          expect(t.sounds[i].start >= t.sounds[i - 1].start, isTrue);
        }
        // The landing tap: with the place haptic, as the piece lands.
        expect(t.sounds.first.call.sfx, Sfx.place);
        expect(t.sounds.first.start, Motion.drop);
      }
      expect(checked, greaterThan(500));
    });

    test('the clear plays its note as it resolves, with the clear haptic', () {
      for (final (before, r) in _moves.where((m) => m.$2.linesCleared > 0)) {
        final t = _timeline(before, r);
        final note = t.sounds.where((s) => s.call.sfx == Sfx.chime).single;
        expect(note.start, t.resolveStart);
        final streak = r.eventsOf<StreakChanged>().single.to;
        expect(note.call.variant, PentatonicScale.noteFor(streak));
      }
    });

    test('a quiet move (no clear) only taps', () {
      final quiet = _moves.firstWhere(
        (m) =>
            m.$2.linesCleared == 0 &&
            m.$2.eventsOf<Fused>().isEmpty &&
            m.$2.eventsOf<MeterChanged>().isEmpty &&
            !m.$2.isGameOver &&
            !m.$2.eventsOf<Dealt>().any((d) => d.pieces.any((p) => p.isPrism)),
      );
      final t = _timeline(quiet.$1, quiet.$2);
      expect(t.sounds.map((s) => s.call.sfx), [Sfx.place]);
    });

    test('NEW BEST has its fanfare', () {
      final t = EventTimeline.newBest();
      expect(t.sounds.single.call.sfx, Sfx.newBest);
    });
  });
}
