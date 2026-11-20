import 'package:chromatile/core/bot/bot_player.dart';
import 'package:chromatile/core/engine/game_engine.dart';
import 'package:chromatile/core/engine/run_stats.dart';
import 'package:chromatile/core/model/tray.dart';
import 'package:chromatile/debug/scene_harness.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/drag_controller.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/ui/hud/game_hud.dart';
import 'package:chromatile/ui/hud/results_card.dart';
import 'package:chromatile/ui/hud/score_display.dart';
import 'package:chromatile/ui/kit/chroma_icon.dart';
import 'package:chromatile/ui/kit/coin_counter.dart';
import 'package:chromatile/ui/screens/game_screen.dart';
import 'package:chromatile/ui/state/game_session.dart';
import 'package:chromatile/ui/state/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  group('S17: HUD, danger, game over, results', s17Tests);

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
    // The HUD counts up to the session's score (§4.5).
    for (var i = 0; i < 60; i++) {
      game.advance(1 / 60);
    }
    await tester.pump();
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

void s17Tests() {
  void phone(WidgetTester tester) {
    fakeSensors(tester);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  ChromatileGame gameOf(WidgetTester tester) => tester
      .state<ConsumerState<GameScreen>>(find.byType(GameScreen))
      .ref
      .read(chromatileGameProvider);

  testWidgets('danger_state: the wells pulse and the chase line shows', (
    tester,
  ) async {
    phone(tester);
    await pumpScene(tester, 'danger_state');
    await settle(tester);
    final game = gameOf(tester);
    expect(game.danger.value, isTrue);
    expect(game.dangerLevel, closeTo(1, 0.01)); // the pulse's peak
    final score = tester.widget<ScoreDisplay>(find.byType(ScoreDisplay));
    expect(score.chase, closeTo((5390 - 5040) / 560, 1e-9));
    expect(tester.takeException(), isNull);
  });

  testWidgets('game_over_results: the card, then Replay starts a new run', (
    tester,
  ) async {
    phone(tester);
    await pumpScene(tester, 'game_over_results');
    await settle(tester);
    final game = gameOf(tester);
    expect(game.state.isOver, isTrue);
    expect(game.state.score, 5288);
    expect(game.gameOver.resultsShown, isTrue);
    expect(find.byType(ResultsCard), findsOneWidget);
    expect(find.text('312 short of your best'), findsOneWidget);
    expect(find.text('OUT OF MOVES'), findsOneWidget);
    expect(find.text('41'), findsOneWidget); // lines
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Replay'));
    await tester.pump();
    expect(game.state.turn, 0);
    expect(game.state.isOver, isFalse);
    expect(game.state.best, 5600);
    expect(game.gameOver.active, isFalse);
    expect(game.ticker.value, 0);
    expect(game.stats, const RunStats());
    expect(find.byType(ResultsCard), findsNothing);
  });

  testWidgets('a full Classic loop: start → game over → replay', (
    tester,
  ) async {
    phone(tester);
    final game = await pumpGame(tester);
    // Fill the board fast: always the first legal spot of the first piece.
    var moves = 0;
    while (!game.state.isOver && moves < 400) {
      final s = game.state;
      var placed = false;
      for (final slot in s.tray.occupiedSlots) {
        final shape = s.tray[slot]!.shape;
        for (var r = 0; r < 8 && !placed; r++) {
          for (var c = 0; c < 8 && !placed; c++) {
            if (GameEngine.canPlace(s.board, shape, r, c)) {
              placed = game.place(slot, r, c).accepted;
            }
          }
        }
        if (placed) break;
      }
      expect(placed, isTrue);
      moves++;
      for (var i = 0; i < 40; i++) {
        game.advance(1 / 60);
      }
    }
    expect(game.state.isOver, isTrue);
    expect(game.stats.placements, moves);
    // The sequence runs to the results card; the best is kept.
    for (var i = 0; i < 300; i++) {
      game.advance(1 / 60);
    }
    await tester.pump();
    expect(find.byType(ResultsCard), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(GameScreen)),
    );
    expect(container.read(bestScoreProvider), game.state.score);
    await tester.tap(find.text('Replay'));
    await tester.pump();
    expect(game.state.turn, 0);
    expect(find.byType(ResultsCard), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('the best score persists in shared_preferences', () async {
    SharedPreferences.setMockInitialValues({BestScoreNotifier.key: 900});
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);
    expect(container.read(bestScoreProvider), 900);
    container.read(bestScoreProvider.notifier).submit(1200);
    expect(prefs.getInt(BestScoreNotifier.key), 1200);
    container.read(bestScoreProvider.notifier).submit(100);
    expect(container.read(bestScoreProvider), 1200);
    // A new session reads it back.
    final next = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(next.dispose);
    expect(next.read(bestScoreProvider), 1200);
  });
}
