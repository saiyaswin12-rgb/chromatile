import 'package:chromatile/core/bot/bot_player.dart';
import 'package:chromatile/core/engine/game_engine.dart';
import 'package:chromatile/core/model/tray.dart';
import 'package:chromatile/debug/scene_harness.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/drag_controller.dart';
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

  /// Drags [slot]'s piece with a real pointer from the tray to [to] in
  /// [steps] moves, one frame each, holds still for [settle] frames so
  /// the spring arrives, then lifts.
  Future<void> drag(
    WidgetTester tester,
    ChromatileGame game,
    TraySlot slot,
    Offset to, {
    int steps = 12,
    int settle = 30,
  }) async {
    final l = game.layout!;
    final from = Offset(
      l.tray.left + l.tray.width / 6 * (2 * slot.index + 1),
      l.tray.center.dy,
    );
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 16));
    for (var i = 1; i <= steps; i++) {
      await gesture.moveTo(Offset.lerp(from, to, i / steps)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (var i = 0; i < settle; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('dragging a piece onto a valid anchor places it there', (
    tester,
  ) async {
    phone(tester);
    final game = await pumpGame(tester);
    final before = game.state;
    final move = BotPlayer.greedy().chooseMove(before)!;
    final piece = before.tray[move.slot]!;
    await drag(
      tester,
      game,
      move.slot,
      game.drag.touchForAnchor(piece.shape, move.row, move.col),
    );
    final (expected, _) = GameEngine().place(
      before,
      move.slot,
      move.row,
      move.col,
    );
    expect(game.state, expected, reason: 'landed exactly on the target');
    expect(game.drag.phase, DragPhase.idle);
    // The HUD follows the session.
    final score = tester.widget<ScoreDisplay>(find.byType(ScoreDisplay));
    expect(score.score, game.state.score);
  });

  testWidgets('an invalid drop leaves the state unchanged', (tester) async {
    phone(tester);
    final game = await pumpGame(tester);
    final before = game.state;
    final slot = before.tray.occupiedSlots.first;
    // Up over the HUD, far from any board cell.
    await drag(tester, game, slot, const Offset(180, 30));
    expect(game.state, same(before));
    expect(game.drag.phase, DragPhase.idle);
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

  testWidgets('drag_preview at 600 ms shows a settled ghost on the anchor', (
    tester,
  ) async {
    phone(tester);
    await pumpScene(
      tester,
      'drag_preview',
      t: const Duration(milliseconds: 600),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final game = tester
        .state<ConsumerState<GameScreen>>(find.byType(GameScreen))
        .ref
        .read(chromatileGameProvider);
    expect(game.drag.phase, DragPhase.dragging);
    expect(game.drag.anchor, isNotNull);
    expect(game.drag.previewOpacity, 1);
    expect(game.drag.visual!.scale, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('line_clear at 120 ms: 2 lines leaving, shards flying', (
    tester,
  ) async {
    phone(tester);
    await pumpScene(tester, 'line_clear', t: const Duration(milliseconds: 120));
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final game = tester
        .state<ConsumerState<GameScreen>>(find.byType(GameScreen))
        .ref
        .read(chromatileGameProvider);
    expect(game.state.turn, 1);
    expect(game.player.active, 1);
    expect(game.player.isLocked, isTrue);
    expect(game.particles.count, greaterThan(50));
    expect(game.particles.peak, lessThanOrEqualTo(400));
    // S16 exit criterion: log the particle budget the whole clear uses.
    for (var i = 0; i < 120; i++) {
      game.advance(1 / 120);
    }
    expect(game.particles.peak, lessThanOrEqualTo(400));
    // ignore: avoid_print
    print('line_clear peak particles: ${game.particles.peak} / 400');
    expect(game.state.board.cellAt(7, 0).isEmpty, isTrue);
    expect(tester.takeException(), isNull);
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
