import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'debug/scene_harness.dart';
import 'services/audio_service.dart';
import 'theme/tokens.dart';
import 'theme/typography.dart';
import 'ui/kit/app_scroll_behavior.dart';
import 'ui/screens/game_screen.dart';
import 'ui/state/audio_state.dart';
import 'ui/state/game_session.dart';

/// Root widget.
///
/// With a scene request (`?scene=<id>&t=<ms>` on web, `--dart-define=SCENE`
/// on Android) it shows that §9.1 scene instead of the app.
///
/// Otherwise the Classic [GameScreen] (S14). Home and navigation replace
/// this direct start in S28/S29.
class ChromatileApp extends StatelessWidget {
  const ChromatileApp({super.key, this.scene, this.prefs, this.audio});

  /// The scene to show; [ChromatileApp.fromEnvironment] reads it from the
  /// URL or the dart-defines.
  final SceneRequest? scene;

  /// The stored preferences (best score); scenes never use them, so their
  /// captures don't depend on what was played before.
  final SharedPreferences? prefs;

  /// The platform audio (`main`); null keeps the app silent (tests and
  /// scenes, except the debug Sound Board).
  final AudioService? audio;

  /// The app with the scene requested by the environment, if any.
  factory ChromatileApp.fromEnvironment({
    Key? key,
    SharedPreferences? prefs,
    AudioService? audio,
  }) => ChromatileApp(
    key: key,
    scene: SceneRequest.resolve(),
    prefs: prefs,
    audio: audio,
  );

  @override
  Widget build(BuildContext context) {
    final request = scene;
    final store = prefs;
    final sound = audio;
    return ProviderScope(
      overrides: [
        if (request == null && store != null)
          sharedPreferencesProvider.overrideWithValue(store),
        if (sound != null) audioServiceProvider.overrideWithValue(sound),
      ],
      child: WidgetsApp(
        title: 'Chromatile',
        color: Tokens.bgDeep,
        debugShowCheckedModeBanner: false,
        textStyle: Typography.bodyRegular,
        // No Material anywhere (§3.9): a plain WidgetsApp, and app-wide
        // scrolling without the platform overscroll glow.
        builder: (context, _) => ScrollConfiguration(
          behavior: const ChromatileScrollBehavior(),
          child: AudioHost(
            child: request != null
                ? SceneHost(request: request)
                : const GameScreen(),
          ),
        ),
      ),
    );
  }
}
