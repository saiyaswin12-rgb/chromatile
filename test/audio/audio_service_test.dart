// AudioService logic (BUILD_PLAN §5, P5.2; SESSIONS S27 steps 1, 3, 4):
// pooling with a polyphony limit, volumes and settings, the music
// crossfades, the danger low-pass switch at the same position, ducking,
// the app lifecycle and the web's first-gesture rule. Runs on the
// recording backend: no platform players.
import 'package:chromatile/services/audio_service.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter_test/flutter_test.dart';

Future<(AudioService, RecordingAudioBackend)> _service() async {
  final backend = RecordingAudioBackend();
  final audio = AudioService(backend, autoTick: false);
  await audio.init();
  return (audio, backend);
}

double _secs(Duration d) => d.inMicroseconds / 1e6;

/// Lets the service's async starts (seek, play) finish.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('SFX', () {
    test('an uninitialized service plays nothing', () {
      final backend = RecordingAudioBackend();
      AudioService(backend, autoTick: false).playSfx(Sfx.place);
      expect(backend.log, isEmpty);
    });

    test('init preloads one voice per file', () async {
      final (_, backend) = await _service();
      expect(backend.voicesMade, Sfx.allFiles.length);
    });

    test('voices are pooled up to the polyphony limit', () async {
      final (audio, backend) = await _service();
      final made = backend.voicesMade;
      for (var i = 0; i < 7; i++) {
        audio.playSfx(Sfx.place);
      }
      await _settle();
      expect(backend.played.where((f) => f == 'place_1.wav').length, 7);
      expect(
        backend.voicesMade - made,
        AudioMix.polyphony(Sfx.place) - 1,
        reason: 'the pool grows to its limit and then reuses',
      );
    });

    test('the volume is mix level × gain × SFX volume', () async {
      final (audio, backend) = await _service();
      audio
        ..applySettings(
          sound: true,
          music: true,
          sfxVolume: 0.5,
          musicVolume: 1,
        )
        ..play(const SfxCall(Sfx.prism, gain: 0.6));
      final v = backend.log.lastWhere((e) => e.action == 'play').value!;
      expect(v as double, closeTo(AudioMix.gain(Sfx.prism) * 0.6 * 0.5, 1e-9));
    });

    test('sound off or SFX volume 0 is silent', () async {
      final (audio, backend) = await _service();
      audio
        ..applySettings(sound: false, music: true, sfxVolume: 1, musicVolume: 1)
        ..playSfx(Sfx.uiTap)
        ..applySettings(sound: true, music: true, sfxVolume: 0, musicVolume: 1)
        ..playSfx(Sfx.uiTap);
      expect(backend.played, isEmpty);
    });

    test('every sound\'s mix level is a safe gain', () {
      for (final s in Sfx.values) {
        expect(AudioMix.gain(s), inExclusiveRange(0, 1));
        expect(AudioMix.polyphony(s), inInclusiveRange(1, 4));
      }
    });
  });

  group('music', () {
    test('crossfades from the menu loop to the game loop', () async {
      final (audio, backend) = await _service();
      audio.playMusic(MusicTrack.menu);
      await _settle();
      audio.tick(_secs(Motion.musicCrossfade));
      expect(audio.musicLevel('music_menu.ogg'), 1);
      audio.playMusic(MusicTrack.game);
      await _settle();
      audio.tick(_secs(Motion.musicCrossfade) / 2);
      expect(audio.musicLevel('music_menu.ogg'), closeTo(0.5, 0.01));
      expect(audio.musicLevel('music_game.ogg'), closeTo(0.5, 0.01));
      audio.tick(_secs(Motion.musicCrossfade) / 2 + 0.01);
      expect(audio.musicLevel('music_game.ogg'), 1);
      expect(audio.musicPlaying('music_menu.ogg'), isFalse);
      expect(
        backend.log.map((e) => e.toString()),
        containsAllInOrder([
          'musicPlay music_menu.ogg',
          'musicPlay music_game.ogg',
          'musicPause music_menu.ogg',
        ]),
      );
    });

    test('§4.5 danger: switches to the low-passed twin at the same '
        'position, and back', () async {
      final (audio, backend) = await _service();
      audio.playMusic(MusicTrack.game);
      await _settle();
      audio.tick(2);
      backend.positions['music_game.ogg'] = const Duration(seconds: 42);
      audio.danger = true;
      await _settle();
      expect(audio.audibleMusic, MusicTrack.gameFiltered);
      expect(
        backend.log.map((e) => e.toString()),
        containsAllInOrder([
          'seek music_game_lp.ogg 0:00:42.000000',
          'musicPlay music_game_lp.ogg',
        ]),
      );
      audio.tick(_secs(Motion.musicFilter) + 0.01);
      expect(audio.musicLevel('music_game_lp.ogg'), 1);
      expect(audio.musicPlaying('music_game.ogg'), isFalse);

      backend.positions['music_game_lp.ogg'] = const Duration(seconds: 50);
      audio.danger = false;
      await _settle();
      expect(
        backend.log.map((e) => e.toString()),
        contains('seek music_game.ogg 0:00:50.000000'),
      );
      audio.tick(_secs(Motion.musicFilter) + 0.01);
      expect(audio.musicLevel('music_game.ogg'), 1);
      expect(audio.musicLevel('music_game_lp.ogg'), 0);
    });

    test('the danger state only filters the game loop', () async {
      final (audio, _) = await _service();
      audio
        ..playMusic(MusicTrack.menu)
        ..danger = true;
      expect(audio.audibleMusic, MusicTrack.menu.file);
    });

    test('music off and the music volume', () async {
      final (audio, backend) = await _service();
      audio.playMusic(MusicTrack.game);
      await _settle();
      audio
        ..tick(2)
        ..applySettings(
          sound: true,
          music: true,
          sfxVolume: 1,
          musicVolume: 0.5,
        )
        ..tick(1);
      final v =
          backend.log.lastWhere((e) => e.action == 'musicVolume').value!
              as double;
      expect(v, closeTo(AudioMix.music * 0.5, 1e-9));
      audio
        ..applySettings(sound: true, music: false, sfxVolume: 1, musicVolume: 1)
        ..tick(1);
      expect(audio.musicPlaying('music_game.ogg'), isFalse);
    });

    test('a big moment dips the music, which then recovers', () async {
      final (audio, backend) = await _service();
      audio.playMusic(MusicTrack.game);
      await _settle();
      audio
        ..tick(2)
        ..playSfx(Sfx.burst)
        ..tick(_secs(Motion.musicDipAttack) + 0.001);
      double last() =>
          backend.log.lastWhere((e) => e.action == 'musicVolume').value!
              as double;
      expect(last(), closeTo(AudioMix.music * AudioMix.musicDip, 1e-6));
      audio.tick(_secs(Motion.musicDipRecover) + 0.01);
      expect(last(), closeTo(AudioMix.music, 1e-9));
    });
  });

  group('ducking and lifecycle', () {
    test('duck: SFX muted and the music fades out until unduck', () async {
      final (audio, backend) = await _service();
      audio.playMusic(MusicTrack.game);
      await _settle();
      audio
        ..tick(2)
        ..duck()
        ..playSfx(Sfx.place)
        ..tick(_secs(Motion.musicDuck) + 0.01);
      expect(backend.played, isEmpty);
      expect(audio.musicPlaying('music_game.ogg'), isFalse);
      audio.unduck();
      await _settle();
      audio
        ..tick(1)
        ..playSfx(Sfx.place);
      expect(audio.musicLevel('music_game.ogg'), 1);
      expect(backend.played, ['place_1.wav']);
    });

    test(
      'the app in the background stops the music; back, it resumes',
      () async {
        final (audio, backend) = await _service();
        audio.playMusic(MusicTrack.game);
        await _settle();
        audio
          ..tick(2)
          ..pauseApp();
        expect(audio.musicPlaying('music_game.ogg'), isFalse);
        expect(backend.log.last.toString(), 'musicPause music_game.ogg');
        audio.resumeApp();
        await _settle();
        expect(audio.musicPlaying('music_game.ogg'), isTrue);
      },
    );

    test(
      'web: music refused before a gesture starts on the first one',
      () async {
        final (audio, backend) = await _service();
        backend.blockMusic = true;
        audio.playMusic(MusicTrack.game);
        await _settle();
        expect(audio.musicPlaying('music_game.ogg'), isFalse);
        backend.blockMusic = false;
        audio.userGesture();
        await _settle();
        expect(audio.musicPlaying('music_game.ogg'), isTrue);
      },
    );
  });
}
