// AudioService (BUILD_PLAN §5, P5.2; SESSIONS S27): volumes, variations,
// music crossfades, the danger low-pass, ducking, silent mode, pausing.
import 'dart:math' as math;

import 'package:chromatile/services/audio/audio_service.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'recording_audio.dart';

const second = Duration(seconds: 1);
const game = MusicTrack.game;

void main() {
  late RecordingAudioBackend backend;
  late AudioService audio;
  setUp(() {
    backend = RecordingAudioBackend();
    audio = AudioService(backend, random: math.Random(1));
  });

  test('init preloads every file with its voice limit', () async {
    await audio.init();
    expect(
      backend.loaded.length,
      [for (final s in Sfx.values) ...s.files].length,
    );
    for (final s in Sfx.values) {
      expect(s.voices, inInclusiveRange(1, 3), reason: s.name);
      for (var i = 0; i < s.files.length; i++) {
        expect(backend.loaded[s.asset(i)], s.voices);
      }
    }
    expect(backend.prepared, [game.lowAsset]);
  });

  group('one-shots', () {
    test('play at their mix level times the gain and the SFX volume', () {
      audio.play(Sfx.fuse);
      audio.sfxVolume = 0.5;
      audio.play(Sfx.fuse, gain: 0.4);
      expect(backend.played.map((p) => p.$1), [
        Sfx.fuse.asset(0),
        Sfx.fuse.asset(0),
      ]);
      expect(backend.played.map((p) => p.$2), [
        Sfx.fuse.volume,
        closeTo(Sfx.fuse.volume * 0.2, 1e-9),
      ]);
      audio.sfxVolume = 0;
      audio.play(Sfx.fuse);
      expect(backend.played.length, 2);
    });

    test('place uses all 3 variations, never one twice in a row', () {
      for (var i = 0; i < 60; i++) {
        audio.play(Sfx.place);
      }
      final files = [for (final p in backend.played) p.$1];
      expect(files.toSet(), {for (var i = 0; i < 3; i++) Sfx.place.asset(i)});
      for (var i = 1; i < files.length; i++) {
        expect(files[i], isNot(files[i - 1]));
      }
    });
  });

  group('music', () {
    void run(void Function(FakeAsync clock) body) => fakeAsync((clock) {
      body(clock);
      audio.dispose();
      clock.flushTimers();
    });
    double level(String asset) => backend.loops[asset]!;

    test('fades in to the mix level, then the fader stops', () {
      run((clock) {
        audio.playMusic(game);
        clock.elapse(Motion.musicCrossfade ~/ 2);
        expect(level(game.asset), inExclusiveRange(0, AudioService.musicMix));
        clock.elapse(Motion.musicCrossfade);
        expect(level(game.asset), closeTo(AudioService.musicMix, 1e-9));
        expect(clock.periodicTimerCount, 0);
      });
    });

    test('menu and game crossfade; the old loop is stopped', () {
      run((clock) {
        audio.playMusic(MusicTrack.menu);
        clock.elapse(second * 3);
        audio.playMusic(game);
        clock.elapse(Motion.musicCrossfade ~/ 2);
        expect(level(MusicTrack.menu.asset), greaterThan(0));
        expect(level(game.asset), greaterThan(0));
        clock.elapse(second * 3);
        expect(backend.loops.keys, [game.asset]);
      });
    });

    test('danger crossfades to the aligned low-passed twin and back', () {
      run((clock) {
        audio.playMusic(game);
        clock.elapse(second * 3);
        audio.setDanger(true);
        clock.elapse(second * 3);
        expect(backend.aligned[game.lowAsset], game.asset);
        expect(level(game.lowAsset!), closeTo(AudioService.musicMix, 1e-9));
        expect(level(game.asset), 0, reason: 'runs on silently');
        audio.setDanger(false);
        clock.elapse(second * 3);
        expect(backend.loops.keys, [game.asset]);
        expect(level(game.asset), closeTo(AudioService.musicMix, 1e-9));
        expect(backend.starts[game.asset], 1, reason: 'never restarted');
      });
    });

    test('danger that flips mid-fade ends in the last state', () {
      run((clock) {
        audio.playMusic(game);
        clock.elapse(second * 3);
        for (final on in [true, false, true]) {
          audio.setDanger(on);
          clock.elapse(const Duration(milliseconds: 200));
        }
        clock.elapse(second * 3);
        expect(level(game.lowAsset!), closeTo(AudioService.musicMix, 1e-9));
        expect(level(game.asset), 0);
      });
    });

    test('the music volume applies at once; 0 is silent', () {
      run((clock) {
        audio.playMusic(game);
        clock.elapse(second * 3);
        audio.musicVolume = 0.5;
        expect(level(game.asset), closeTo(AudioService.musicMix / 2, 1e-9));
        audio.musicVolume = 0;
        expect(level(game.asset), 0);
      });
    });

    test('a big sound dips the music for a moment', () {
      run((clock) {
        audio.playMusic(game);
        clock.elapse(second * 3);
        audio.play(Sfx.prism);
        clock.elapse(const Duration(milliseconds: 300));
        expect(
          level(game.asset),
          closeTo(AudioService.musicMix * AudioService.momentDuck, 1e-9),
        );
        clock.elapse(second * 2);
        expect(level(game.asset), closeTo(AudioService.musicMix, 1e-9));
        expect(clock.periodicTimerCount, 0);
      });
    });

    test('ads duck everything until they end (S46)', () {
      run((clock) {
        audio.playMusic(game);
        clock.elapse(second * 3);
        audio.duck();
        audio.play(Sfx.place);
        expect(level(game.asset), 0);
        expect(backend.played, isEmpty);
        audio.unduck();
        expect(level(game.asset), closeTo(AudioService.musicMix, 1e-9));
      });
    });

    test('silent mode mutes, and sound returns with the ringer', () {
      run((clock) {
        audio.init();
        clock.flushMicrotasks();
        audio.playMusic(game);
        clock.elapse(second * 3);
        backend.changeSilent(true);
        audio.play(Sfx.place);
        expect((level(game.asset), backend.played.length), (0, 0));
        backend.changeSilent(false);
        audio.play(Sfx.place);
        expect(level(game.asset), closeTo(AudioService.musicMix, 1e-9));
        expect(backend.played.length, 1);
      });
    });

    test('the background pauses the loops and mutes the sounds', () {
      run((clock) {
        audio.playMusic(game);
        clock.elapse(second * 3);
        audio.pause();
        audio.play(Sfx.place);
        expect((backend.paused, backend.played.length), (true, 0));
        audio.resume();
        audio.play(Sfx.place);
        expect((backend.paused, backend.played.length), (false, 1));
      });
    });
  });
}
