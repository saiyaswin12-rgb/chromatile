// Audio in the UI (BUILD_PLAN §5, P5.2–P5.3; SESSIONS S27): the game screen
// starts the music, follows Settings and the app lifecycle, its controls
// click, and the debug Sound Board plays everything.
import 'package:chromatile/debug/scene_harness.dart';
import 'package:chromatile/debug/sound_board.dart';
import 'package:chromatile/services/audio/audio_service.dart';
import 'package:chromatile/ui/kit/chroma_icon.dart';
import 'package:chromatile/ui/kit/glass_button.dart';
import 'package:chromatile/ui/kit/glass_toggle.dart';
import 'package:chromatile/ui/kit/ui_feedback.dart';
import 'package:chromatile/ui/screens/game_screen.dart';
import 'package:chromatile/ui/state/game_session.dart';
import 'package:chromatile/ui/state/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../services/recording_audio.dart';
import 'fake_sensors.dart';
import 'real_fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  late RecordingAudioBackend backend;
  late AudioService audio;
  setUp(() {
    backend = RecordingAudioBackend();
    audio = AudioService(backend);
  });

  Future<ProviderContainer> pump(WidgetTester tester, Widget child) async {
    fakeSensors(tester);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(
      () => Future.wait([for (final load in SceneHarness.preloads) load()]),
    );
    final container = ProviderContainer(
      overrides: [
        gameSeedProvider.overrideWithValue(21),
        audioServiceProvider.overrideWithValue(audio),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MediaQuery.fromView(
          view: tester.view,
          child: Directionality(textDirection: TextDirection.ltr, child: child),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));
    return container;
  }

  // Lets the fades and sequences end before the test does.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await audio.dispose();
  }

  testWidgets('the game screen plays the game loop and follows Settings', (
    tester,
  ) async {
    final container = await pump(tester, const GameScreen());
    expect(audio.track, MusicTrack.game);
    expect(audio.sfxVolume, 1);
    container
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(sound: false, musicVolume: 0.3));
    await tester.pump();
    expect((audio.sfxVolume, audio.musicVolume), (0, 0.3));
    container
        .read(settingsProvider.notifier)
        .update((s) => s.copyWith(sound: true, soundVolume: 0.7, music: false));
    await tester.pump();
    expect((audio.sfxVolume, audio.musicVolume), (0.7, 0));
    await finish(tester);
  });

  testWidgets('the music stops while the app is hidden', (tester) async {
    await pump(tester, const GameScreen());
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    expect(backend.paused, isTrue);
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    expect(backend.paused, isFalse);
    await finish(tester);
  });

  testWidgets('kit controls report their action, disabled ones do not', (
    tester,
  ) async {
    final actions = <UiAction>[];
    await pump(
      tester,
      UiFeedback(
        onAction: actions.add,
        child: Column(
          children: [
            GlassButton(label: 'Go', onTap: () {}),
            GlassButton(label: 'Back', action: UiAction.back, onTap: () {}),
            const GlassButton(label: 'Off'),
            GlassToggle(value: true, onChanged: (_) {}),
          ],
        ),
      ),
    );
    for (final label in ['Go', 'Back', 'Off']) {
      await tester.tap(find.text(label));
    }
    await tester.tap(find.byType(GlassToggle));
    await tester.pump(const Duration(seconds: 1));
    expect(actions, [UiAction.tap, UiAction.back, UiAction.tap]);
  });

  testWidgets('debug: pause opens the Sound Board; closing restores the game', (
    tester,
  ) async {
    await pump(tester, const GameScreen());
    await tester.tap(find.bySemanticsLabel(RegExp('^Pause')));
    await tester.pump();
    expect(find.byType(SoundBoard), findsOneWidget);
    await tester.tap(find.byType(GlassToggle).first);
    await tester.pump();
    expect(audio.track, MusicTrack.menu);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is ChromaIcon && w.kind == ChromaIconKind.close,
      ),
    );
    await tester.pump();
    expect(find.byType(SoundBoard), findsNothing);
    expect(audio.track, MusicTrack.game);
    await finish(tester);
  });

  testWidgets('the Sound Board plays every sound, the scale and the chain', (
    tester,
  ) async {
    await pump(tester, const SoundBoard());
    final list = find.byType(Scrollable);
    Future<List<String>> tap(String label, Duration wait) async {
      final from = backend.played.length;
      final button = find.text(label, skipOffstage: false);
      await tester.scrollUntilVisible(button, 120, scrollable: list);
      await tester.tap(button);
      await tester.pump(Duration.zero);
      for (var t = Duration.zero; t < wait; t += wait ~/ 40) {
        await tester.pump(wait ~/ 40);
      }
      return [for (final p in backend.played.skip(from)) p.$1];
    }

    expect(await tap('Combo', const Duration(seconds: 5)), [
      for (var i = 0; i < 10; i++) Sfx.chime.asset(i),
    ]);
    expect(
      await tap('Chain ×3', const Duration(seconds: 3)),
      hasLength(SoundBoard.chainCues().length),
    );
    expect(await tap('Place ×20', const Duration(seconds: 10)), hasLength(20));
    for (final (label, sfx) in [
      ('pickup', Sfx.pickup),
      ('clear 4', Sfx.clear4),
      ('burst', Sfx.burst),
      ('purchase', Sfx.purchase),
    ]) {
      expect(await tap(label, const Duration(milliseconds: 200)), [
        sfx.asset(0),
      ]);
    }
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets('the Sound Board says so when the phone goes silent', (
    tester,
  ) async {
    await tester.runAsync(audio.init);
    await pump(tester, const SoundBoard());
    final notice = find.textContaining('on silent or vibrate');
    expect(notice, findsNothing);
    backend.changeSilent(true);
    await tester.pump();
    expect(notice, findsOneWidget);
    backend.changeSilent(false);
    await tester.pump();
    expect(notice, findsNothing);
    await finish(tester);
  });
}
