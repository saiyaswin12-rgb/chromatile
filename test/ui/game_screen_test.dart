import 'package:chromatile/core/bot/bot_player.dart';
import 'package:chromatile/debug/scene_harness.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/ui/hud/game_hud.dart';
import 'package:chromatile/ui/hud/score_display.dart';
import 'package:chromatile/ui/kit/chroma_icon.dart';
import 'package:chromatile/ui/kit/coin_counter.dart';
import 'package:chromatile/ui/screens/game_screen.dart';
import 'package:chromatile/ui/state/game_session.dart';
import 'package:chromatile/ui/state/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_sensors.dart';
import 'real_fonts.dart';
import 'scene_harness_test.dart' show pumpScene;

class _LeftHanded extends SettingsNotifier {
  @override
  Settings build() => const Settings(leftHanded: true);
}

/// Pumps the game screen on a phone-sized view and lets the Flame game load.
Future<ChromatileGame> pumpGame(
  WidgetTester tester, {
  List<Object> overrides = const [],
  bool leftHanded = false,
}) async {
  await tester.runAsync(
    () => Future.wait([for (final load in SceneHarness.preloads) load()]),
  );
  late ChromatileGame game;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        gameSeedProvider.overrideWithValue(21),
        if (leftHanded) settingsProvider.overrideWith(_LeftHanded.new),
      ],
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
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 16));
  }
  return game;
}

void main() {
  setUpAll(loadRealFonts);
  tearDown(() => SceneClock.freeze(null));

  void phone(WidgetTester tester) {
    fakeSensors(tester);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('the game screen loads its game and lays out per §6.2', (
    tester,
  ) async {
    phone(tester);
    final game = await pumpGame(tester);
    expect(game.isLoaded, isTrue);
    expect(game.layout, GameScreenLayout.compute(const Size(360, 800)));
    expect(find.byType(GameHud), findsOneWidget);
    // HUD inside the top 12%.
    final hud = tester.getRect(find.byType(GameHud));
    expect(hud.top, 0);
    expect(hud.height, closeTo(96, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('debug taps on the tray and board place a piece', (tester) async {
    phone(tester);
    final game = await pumpGame(tester);
    final before = game.state;
    final move = BotPlayer.greedy().chooseMove(before)!;
    final l = game.layout!;
    final slotCenter = Offset(
      l.tray.left + l.tray.width / 6 * (2 * move.slot.index + 1),
      l.tray.center.dy,
    );
    await tester.tapAt(slotCenter);
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.selectedSlot, move.slot);
    final cell = l.boardLayout.cellRect(move.row, move.col).center;
    await tester.tapAt(l.board.topLeft + cell);
    await tester.pump(const Duration(milliseconds: 16));
    expect(game.state.turn, before.turn + 1);
    expect(game.state.tray[move.slot], isNull);
    // The HUD follows the session.
    final score = tester.widget<ScoreDisplay>(find.byType(ScoreDisplay));
    expect(score.score, game.state.score);
    // Let the double-tap recognizer's timer run out.
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('left-handed mirrors the HUD', (tester) async {
    phone(tester);
    await pumpGame(tester, leftHanded: true);
    final pause = tester.getCenter(
      find.byWidgetPredicate(
        (w) => w is ChromaIcon && w.kind == ChromaIconKind.pause,
      ),
    );
    final coins = tester.getCenter(find.byType(CoinCounter));
    expect(pause.dx, greaterThan(coins.dx));
  });

  for (final id in const ['game_screen_layout', 'game_screen_left_handed']) {
    testWidgets('$id renders', (tester) async {
      phone(tester);
      await pumpScene(tester, id);
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.byType(GameScreen), findsOneWidget);
      // The scene's scoped start state (a bot mid-game) reached the game.
      expect(
        tester.widget<ScoreDisplay>(find.byType(ScoreDisplay)).score,
        greaterThan(0),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
