import 'package:chromatile/app.dart';
import 'package:chromatile/debug/scene_harness.dart';
import 'package:chromatile/theme/tokens.dart';
import 'package:chromatile/ui/screens/game_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_sensors.dart';

void main() {
  testWidgets('without a scene the app opens the Classic game on bgDeep', (
    tester,
  ) async {
    fakeSensors(tester);
    await tester.runAsync(
      () => Future.wait([for (final load in SceneHarness.preloads) load()]),
    );
    await tester.pumpWidget(const ChromatileApp());
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.byType(GameScreen), findsOneWidget);
    final box = tester.widget<ColoredBox>(
      find
          .descendant(
            of: find.byType(GameScreen),
            matching: find.byType(ColoredBox),
          )
          .first,
    );
    expect(box.color, Tokens.bgDeep);
    expect(tester.takeException(), isNull);
  });
}
