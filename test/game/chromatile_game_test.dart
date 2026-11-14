import 'package:chromatile/core/bot/bot_player.dart';
import 'package:chromatile/core/engine/game_engine.dart';
import 'package:chromatile/core/engine/game_state.dart';
import 'package:chromatile/core/engine/resolution_result.dart';
import 'package:chromatile/core/model/board_state.dart';
import 'package:chromatile/core/model/tray.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/game/tray/workbench.dart';
import 'package:chromatile/theme/tokens.dart';
import 'package:chromatile/ui/state/game_session.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChromatileGame', () {
    test('an accepted move updates the state and publishes it', () async {
      final game = ChromatileGame(seed: 7);
      final before = game.state;
      final move = BotPlayer.greedy().chooseMove(before)!;
      final results = <ResolutionResult>[];
      final states = <GameState>[];
      game.results.listen(results.add);
      game.states.listen(states.add);

      final result = game.place(move.slot, move.row, move.col);

      expect(result.accepted, isTrue);
      expect(game.state, isNot(before));
      expect(game.state.turn, before.turn + 1);
      expect(results, [result]);
      expect(states, [game.state]);
      // Same as the engine alone (the game adds no rules).
      final (expected, _) = GameEngine().place(
        before,
        move.slot,
        move.row,
        move.col,
      );
      expect(game.state, expected);
    });

    test('a rejected move leaves the state unchanged', () {
      final game = ChromatileGame(seed: 7);
      final move = BotPlayer.greedy().chooseMove(game.state)!;
      game.place(move.slot, move.row, move.col);
      final before = game.state;
      final states = <GameState>[];
      game.states.listen(states.add);
      // The slot is empty now.
      final result = game.place(move.slot, move.row, move.col);
      expect(result.accepted, isFalse);
      expect(game.state, same(before));
      expect(states, isEmpty);
    });

    test('debug tap mode: pick a slot, then tap a cell', () {
      final game = ChromatileGame(seed: 11);
      final move = BotPlayer.greedy().chooseMove(game.state)!;
      expect(game.debugTapCell(move.row, move.col), isNull); // nothing picked
      game.debugTapSlot(move.slot);
      expect(game.selectedSlot, move.slot);
      game.debugTapSlot(move.slot);
      expect(game.selectedSlot, isNull, reason: 'a second tap unpicks');
      game.debugTapSlot(move.slot);
      final result = game.debugTapCell(move.row, move.col)!;
      expect(result.accepted, isTrue);
      expect(game.selectedSlot, isNull);
      expect(game.state.tray[move.slot], isNull);
    });

    test('debug taps play a whole run, and a tap after game over restarts', () {
      final game = ChromatileGame(seed: 3);
      final bot = BotPlayer.heuristic();
      var moves = 0;
      while (!game.state.isOver && moves < 400) {
        final m = bot.chooseMove(game.state)!;
        game.debugTapSlot(m.slot);
        expect(game.debugTapCell(m.row, m.col)!.accepted, isTrue);
        moves++;
      }
      expect(game.state.isOver, isTrue);
      final best = game.state.best;
      game.debugTapSlot(TraySlot.left);
      expect(game.state.isOver, isFalse);
      expect(game.state.score, 0);
      expect(game.state.best, best);
      expect(game.state.board, BoardState.empty());
    });

    test('debug taps do nothing when the mode is off', () {
      final game = ChromatileGame(seed: 3, debugTapToPlace: false);
      game.debugTapSlot(TraySlot.left);
      expect(game.selectedSlot, isNull);
      expect(game.debugTapCell(0, 0), isNull);
    });
  });

  group('GameScreenLayout (§6.2)', () {
    test('360 × 800: HUD 12%, tray 24%, board centered between', () {
      final l = GameScreenLayout.compute(const Size(360, 800));
      expect(l.hud, const Rect.fromLTWH(0, 0, 360, 96));
      expect(l.tray, const Rect.fromLTWH(0, 608, 360, 192));
      expect(l.powerUps.bottom, l.tray.top);
      expect(l.board.width, 360 - 2 * Tokens.boardMargin);
      expect(l.board.width, l.board.height);
      expect(l.board.center.dx, 180);
      expect(
        l.board.top - l.hud.bottom,
        closeTo(l.powerUps.top - l.board.bottom, 1e-9),
      );
      expect(l.trayCell, closeTo(l.cell * 0.62, 1e-9));
    });

    test('safe area: HUD below the status bar, tray grows by the nav bar', () {
      final l = GameScreenLayout.compute(
        const Size(411, 914),
        insets: const EdgeInsets.only(top: 24, bottom: 16),
      );
      expect(l.hud.top, 24);
      expect(l.hud.height, closeTo(914 * 0.12, 1e-9));
      expect(l.tray.bottom, 914);
      expect(l.tray.height, closeTo(914 * 0.24 + 16, 1e-9));
      expect(l.trayInset, 16);
      expect(l.board.top, greaterThanOrEqualTo(l.hud.bottom));
      expect(l.board.bottom, lessThanOrEqualTo(l.powerUps.top));
    });

    test('wide screens cap the board; short screens shrink it to fit', () {
      final wide = GameScreenLayout.compute(const Size(800, 1280));
      expect(wide.board.width, Tokens.boardMaxWidth);
      final short = GameScreenLayout.compute(const Size(400, 560));
      expect(
        short.board.top - short.hud.bottom,
        greaterThanOrEqualTo(GameScreenLayout.minBoardGap - 1e-9),
      );
      expect(
        short.board.bottom,
        lessThanOrEqualTo(
          short.powerUps.top - GameScreenLayout.minBoardGap + 1e-9,
        ),
      );
      expect(short.board.width, lessThan(400 - 2 * Tokens.boardMargin));
    });
  });

  test('WorkbenchRenderer maps x to the 3 slots', () {
    expect(WorkbenchRenderer.slotAt(0, 360), 0);
    expect(WorkbenchRenderer.slotAt(119.9, 360), 0);
    expect(WorkbenchRenderer.slotAt(120, 360), 1);
    expect(WorkbenchRenderer.slotAt(359.9, 360), 2);
    expect(WorkbenchRenderer.slotAt(360, 360), 2);
    final r = WorkbenchRenderer.slotRect(
      2,
      const Size(360, 200),
      bottomInset: 20,
    );
    expect(
      r,
      const Rect.fromLTWH(
        240,
        Tokens.brassStrip,
        120,
        200 - Tokens.brassStrip - 20,
      ),
    );
  });

  group('providers', () {
    test('the session follows the game and feeds the best score', () {
      final container = ProviderContainer(
        overrides: [gameSeedProvider.overrideWithValue(5)],
      );
      addTearDown(container.dispose);
      final game = container.read(chromatileGameProvider);
      expect(container.read(gameSessionProvider), game.state);
      final m = BotPlayer.greedy().chooseMove(game.state)!;
      game.place(m.slot, m.row, m.col);
      expect(container.read(gameSessionProvider), game.state);
      expect(container.read(bestScoreProvider), game.state.score);
      container.read(bestScoreProvider.notifier).submit(3);
      expect(container.read(bestScoreProvider), game.state.score);
    });

    test('an initial state override starts the session there', () {
      final start = ChromatileGame(seed: 9).state;
      final container = ProviderContainer(
        overrides: [
          gameSeedProvider.overrideWithValue(1),
          gameInitialStateProvider.overrideWithValue(start),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(gameSessionProvider), start);
    });
  });
}
