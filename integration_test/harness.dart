import 'package:chromatile/debug/scene_harness.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/ui/screens/game_screen.dart';
import 'package:chromatile/ui/state/game_session.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps the real Classic game screen with the session seeded by [seed]
/// and waits until the Flame game has loaded and laid out.
Future<ChromatileGame> pumpClassic(WidgetTester tester, int seed) async {
  await Future.wait([for (final load in SceneHarness.preloads) load()]);
  late ChromatileGame game;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [gameSeedProvider.overrideWithValue(seed)],
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Consumer(
          builder: (context, ref, _) {
            game = ref.read(chromatileGameProvider);
            return const GameScreen();
          },
        ),
      ),
    ),
  );
  await waitFor(
    tester,
    () => game.isLoaded && game.layout != null,
    reason: 'game loaded',
    timeout: const Duration(seconds: 30),
  );
  return game;
}

/// Pumps live frames until [ok] holds, failing after [timeout].
Future<void> waitFor(
  WidgetTester tester,
  bool Function() ok, {
  required String reason,
  Duration timeout = const Duration(seconds: 5),
}) async {
  final watch = Stopwatch()..start();
  while (!ok()) {
    if (watch.elapsed > timeout) fail('timed out waiting for $reason');
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Pumps live frames for [time].
Future<void> runFor(WidgetTester tester, Duration time) async {
  final watch = Stopwatch()..start();
  while (watch.elapsed < time) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}
