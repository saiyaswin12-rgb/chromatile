import 'package:chromatile/app.dart';
import 'package:chromatile/debug/scene_harness.dart';
import 'package:chromatile/debug/scenes/tokens_swatch.dart';
import 'package:chromatile/game/vfx/sky/sky_renderer.dart';
import 'package:chromatile/game/vfx/sky/sky_tilt.dart';
import 'package:chromatile/theme/skins/skin_atlas.dart';
import 'package:chromatile/theme/typography.dart';
import 'package:chromatile/ui/hud/score_display.dart';
import 'package:chromatile/ui/kit/sky_background.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'real_fonts.dart';

/// Opens scene [id] like the app does: the preloads (shader, …) finish for
/// real, then the host's two frames run.
Future<void> pumpScene(
  WidgetTester tester,
  String id, {
  Duration t = Duration.zero,
}) async {
  await tester.runAsync(
    () => Future.wait([for (final load in SceneHarness.preloads) load()]),
  );
  await tester.pumpWidget(ChromatileApp(scene: SceneRequest(id, t)));
  // The preload futures completed in the real zone, so the host's `then`
  // runs on the real microtask queue: give it one real turn.
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(loadRealFonts);
  tearDown(() => SceneClock.freeze(null));

  group('SceneRequest.resolve', () {
    test('reads ?scene=&t= from the URL', () {
      final r = SceneRequest.resolve(
        url: Uri.parse('http://localhost:8080/?scene=tokens_swatch&t=120'),
      );
      expect(
        r,
        const SceneRequest('tokens_swatch', Duration(milliseconds: 120)),
      );
    });

    test('t defaults to 0 and negative t is clamped', () {
      expect(
        SceneRequest.resolve(url: Uri.parse('http://x/?scene=a'))!.t,
        Duration.zero,
      );
      expect(
        SceneRequest.resolve(url: Uri.parse('http://x/?scene=a&t=-5'))!.t,
        Duration.zero,
      );
    });

    test('no scene means the normal app', () {
      expect(SceneRequest.resolve(url: Uri.parse('http://x/')), isNull);
      expect(SceneRequest.resolve(url: Uri.parse('http://x/?scene=')), isNull);
    });
  });

  test('SceneClock freezes time', () {
    const running = Duration(seconds: 9);
    expect(SceneClock.now(running), running);
    SceneClock.freeze(const Duration(milliseconds: 150));
    expect(SceneClock.isFrozen, isTrue);
    expect(SceneClock.now(running), const Duration(milliseconds: 150));
    SceneClock.freeze(null);
    expect(SceneClock.now(running), running);
  });

  for (final size in const [Size(360, 800), Size(1080 / 3, 2400 / 3)]) {
    testWidgets('tokens_swatch renders without overflow at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpScene(tester, 'tokens_swatch');
      expect(find.byType(TokensSwatchScene), findsOneWidget);
      expect(find.text('CHROMATILE'), findsOneWidget);
      expect(find.byType(FixedDigitText), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      expect(SceneClock.frozen, Duration.zero);
    });
  }

  testWidgets('an unknown scene says so instead of crashing', (tester) async {
    await pumpScene(tester, 'nope');
    expect(find.textContaining('Unknown scene "nope"'), findsOneWidget);
  });

  for (final id in const ['sky_default', 'sky_tint_orchid', 'sky_reduced']) {
    testWidgets('$id loads the sky shader and paints it', (tester) async {
      await pumpScene(tester, id);
      expect(SkyRenderer.instance, isNotNull);
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(SkyBackground),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(paint.painter, isNotNull);
      expect(tester.takeException(), isNull);
    });
  }

  for (final id in const [
    'gem_formed',
    'prism_piece_tray',
    'caustic_closeup',
    'board_empty',
    'board_midgame',
    'drag_preview_static',
    'ui_kit_gallery',
    'look_midgame',
  ]) {
    testWidgets('$id renders with every live shader loaded', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpScene(tester, id);
      expect(tester.takeException(), isNull);
    });
  }

  for (final id in const ['skin_candyGlass', 'blocks_on_sky']) {
    testWidgets('$id bakes its atlases and renders without overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SkinAtlasCache.instance.clear();
      await pumpScene(tester, id);
      expect(SkinAtlasCache.instance.atlases, isNotEmpty);
      expect(
        SkinAtlasCache.instance.atlases.length,
        id == 'skin_candyGlass' ? 6 : 1,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'look_midgame and the gallery fit an Android phone with a status bar',
    (tester) async {
      // Pixel 7-like: 411 × 914 dp, a 24 dp status bar (S13 Android check).
      tester.view.physicalSize = const Size(1233, 2742);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 72);
      tester.view.viewPadding = const FakeViewPadding(top: 72);
      addTearDown(tester.view.reset);
      for (final id in const ['look_midgame', 'ui_kit_gallery']) {
        await pumpScene(tester, id);
        expect(tester.takeException(), isNull, reason: id);
      }
      await pumpScene(tester, 'look_midgame');
      // The HUD starts below the status bar.
      final scoreTop = tester.getTopLeft(find.byType(ScoreDisplay)).dy;
      expect(scoreTop, greaterThanOrEqualTo(24));
    },
  );

  test('SkyParams value equality and tilt easing', () {
    expect(const SkyParams(warmth: 0.5), const SkyParams(warmth: 0.5));
    expect(
      const SkyParams().copyWith(reducedMotion: true),
      const SkyParams(reducedMotion: true),
    );
    // A quarter second of easing closes the whole gap; less closes part.
    expect(
      SkyTilt.ease(Offset.zero, const Offset(6, -6), 0.25),
      const Offset(6, -6),
    );
    expect(SkyTilt.ease(Offset.zero, const Offset(6, 0), 0.125).dx, 3);
    expect(SkyTilt.instance.target, Offset.zero); // no sensor in tests
  });

  testWidgets('FixedDigitText gives every digit the same width', (
    tester,
  ) async {
    final style = Typography.score;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FixedDigitText('111', key: const Key('a'), style: style),
              FixedDigitText('888', key: const Key('b'), style: style),
            ],
          ),
        ),
      ),
    );
    final a = tester.getSize(find.byKey(const Key('a')));
    final b = tester.getSize(find.byKey(const Key('b')));
    expect(a.width, b.width);
    expect(a.width, closeTo(3 * FixedDigitText.digitWidth(style), 0.01));
  });
}
