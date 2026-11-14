import 'package:flutter/widgets.dart';

import 'debug/scene_harness.dart';
import 'theme/tokens.dart';
import 'theme/typography.dart';

/// Root widget.
///
/// With a scene request (`?scene=<id>&t=<ms>` on web, `--dart-define=SCENE`
/// on Android) it shows that §9.1 scene instead of the app.
///
/// Otherwise, for now, the P0.8 smoke screen: `bgDeep` with the title. This
/// is the only placeholder allowed by BUILD_PLAN §0.4 rule 6; it is replaced
/// in S12/S28.
class ChromatileApp extends StatelessWidget {
  const ChromatileApp({super.key, this.scene});

  /// The scene to show; [ChromatileApp.fromEnvironment] reads it from the
  /// URL or the dart-defines.
  final SceneRequest? scene;

  /// The app with the scene requested by the environment, if any.
  factory ChromatileApp.fromEnvironment({Key? key}) =>
      ChromatileApp(key: key, scene: SceneRequest.resolve());

  @override
  Widget build(BuildContext context) {
    final request = scene;
    return WidgetsApp(
      title: 'Chromatile',
      color: Tokens.bgDeep,
      debugShowCheckedModeBanner: false,
      textStyle: Typography.bodyRegular,
      builder: (context, _) => request != null
          ? SceneHost(request: request)
          : const ColoredBox(
              color: Tokens.bgDeep,
              child: Center(
                child: Text(
                  'Chromatile',
                  textDirection: TextDirection.ltr,
                  style: Typography.displayBold,
                ),
              ),
            ),
    );
  }
}
