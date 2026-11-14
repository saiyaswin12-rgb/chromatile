// GameEngine + PieceGenerator wiring (S06 step 2): newGame, the §2.4 step
// 11 deal, and the deal-free `preview` used by the bots and the drag
// preview.
import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

import 'engine_test_helpers.dart';

/// Row 7 holds 7 amber blocks; a mono at (7, 7) clears it. The tide block
/// at (3, 3) keeps the board from going Pristine.
const String _almostRow = '''
  ........
  ........
  ........
  ...T....
  ........
  ........
  ........
  AAAAAAA.
''';

void main() {
  group('GameEngine.newGame', () {
    test('deals the first tray from the seed with PieceGenerator', () {
      final engine = GameEngine();
      final state = engine.newGame(seed: 1234);
      final rng = Rng(1234);
      final deal = const PieceGenerator().deal(
        rng,
        BoardState.empty(),
        score: 0,
      );
      expect(state.tray, deal.tray);
      expect(state.rngState, rng.state);
      expect(state.board, BoardState.empty());
      expect((state.score, state.turn, state.isOver), (0, 0, false));
    });

    test('keeps the preset board, best and mode', () {
      final preset = board(_almostRow);
      final state = GameEngine().newGame(
        seed: 5,
        board: preset,
        best: 900,
        mode: GameMode.journey,
      );
      expect(state.board, preset);
      expect((state.best, state.mode), (900, GameMode.journey));
      expect(state.tray.pieces, hasLength(3));
    });

    test('a preset with no room starts the run over (step 12)', () {
      final full = BoardState.fromCells(
        List.filled(GameConfig.cellCount, const Cell.stone()),
      );
      final state = GameEngine().newGame(seed: 5, board: full);
      expect(state.isOver, isTrue);
      expect(
        GameEngine().place(state, TraySlot.left, 0, 0).$2.rejection,
        PlacementRejection.gameOver,
      );
    });

    test('the first deal of an empty board always fits all 3', () {
      for (var seed = 0; seed < 200; seed++) {
        final state = GameEngine().newGame(seed: seed);
        expect(state.tray.pieces, hasLength(3));
        expect(state.tray.pieces.any((p) => p.isPrism), isFalse);
      }
    });
  });

  group('§2.4 step 11 deals with PieceGenerator', () {
    test('uses the post-turn board and score (score band changes)', () {
      // 1,490 + 1 (placement) + 80 × 4 (Prism line) × 1.5 (streak 1) =
      // 1,971: the deal must use the 1,500–4,999 band, not the band of the
      // score before the turn.
      final before = stateOf(
        _almostRow,
        left: piece(PieceShape.mono, amber),
      ).copyWith(score: 1490);
      final (after, result) = play(before, 7, 7);
      expect(after.score, 1971);
      final rng = before.rng;
      final deal = const PieceGenerator().deal(rng, after.board, score: 1971);
      // The pre-turn band would have dealt differently for this seed.
      final early = const PieceGenerator().deal(
        before.rng,
        after.board,
        score: 1490,
      );
      expect(early.tray, isNot(deal.tray));
      expect(after.tray, deal.tray);
      expect(after.rngState, rng.state);
      final dealt = result.events.whereType<Dealt>().single;
      expect(dealt.pieces, deal.tray.pieces);
      expect(dealt.rerolls, deal.rerolls);
      expect(dealt.toJson()['rerolls'], deal.rerolls);
    });

    test('a pending Prism Piece is dealt into the right slot', () {
      final before = stateOf(
        _almostRow,
        left: piece(PieceShape.mono, ember),
      ).copyWith(prismPending: true);
      final (after, _) = play(before, 0, 0);
      expect(after.tray[TraySlot.right], const Piece.prism());
      expect(after.tray[TraySlot.left]!.isPrism, isFalse);
      expect(after.prismPending, isFalse);
      final deal = const PieceGenerator().deal(
        before.rng,
        after.board,
        score: after.score,
        prism: true,
      );
      expect(after.tray, deal.tray);
    });

    test('no deal while the tray still holds pieces', () {
      final before = stateOf(
        _almostRow,
        left: piece(PieceShape.mono, ember),
        right: piece(PieceShape.dominoH, tide),
      );
      final (after, result) = play(before, 0, 0);
      expect(types(result), isNot(contains('dealt')));
      expect(after.rngState, before.rngState);
      expect(after.tray.pieces, [piece(PieceShape.dominoH, tide)]);
    });

    test('the engine deals from its own GameConfig', () {
      // On an all-orchid board (weight 25 + 1 against 1 for the others),
      // bias 1 deals ≈ 0.65 orchid per piece, the default 0.35 ≈ 0.407
      // (0.35 · 26/30 + 0.65 · 0.2 = 0.433 for the first two pieces, less
      // for the third because no deal is all one color).
      final preset = BoardState.fromCells([
        for (var i = 0; i < GameConfig.cellCount; i++)
          i < 25
              ? const Cell.block(ChromaColor.orchid, placementId: 0)
              : const Cell.empty(),
      ]);
      int orchidPieces(GameEngine engine) {
        var orchid = 0;
        for (var seed = 0; seed < 300; seed++) {
          final state = engine.newGame(seed: seed, board: preset);
          orchid += state.tray.pieces
              .where((p) => p.color == ChromaColor.orchid)
              .length;
        }
        return orchid;
      }

      final biased = orchidPieces(
        GameEngine(config: const GameConfig(colorBiasProbability: 1)),
      );
      final standard = orchidPieces(GameEngine());
      expect(biased / 900, closeTo(0.65, 0.06));
      expect(standard / 900, closeTo(0.407, 0.05));
    });
  });

  group('GameEngine.preview', () {
    test('matches place for a piece that is not the last', () {
      final state = stateOf(
        _almostRow,
        left: piece(PieceShape.mono, amber),
        middle: piece(PieceShape.o2, tide),
      );
      final (placed, placedResult) = GameEngine().place(
        state,
        TraySlot.left,
        7,
        7,
      );
      final (previewed, previewResult) = GameEngine().preview(
        state,
        TraySlot.left,
        7,
        7,
      );
      expect(previewed, placed);
      expect(previewResult.toJson(), placedResult.toJson());
    });

    test('the last piece: no deal, no game over check, Rng untouched', () {
      final state = stateOf(_almostRow, left: piece(PieceShape.mono, amber));
      final (previewed, result) = GameEngine().preview(
        state,
        TraySlot.left,
        7,
        7,
      );
      expect(types(result), isNot(contains('dealt')));
      expect(types(result), isNot(contains('gameOver')));
      expect(previewed.tray.isEmpty, isTrue);
      expect(previewed.rngState, state.rngState);
      expect(previewed.isOver, isFalse);
      expect(previewed.score, 481);
    });

    test('leaves no undo snapshot and keeps the existing one', () {
      final engine = GameEngine();
      final state = stateOf(
        _almostRow,
        left: piece(PieceShape.mono, amber),
        middle: piece(PieceShape.mono, tide),
        right: piece(PieceShape.mono, ember),
      );
      engine.preview(state, TraySlot.left, 0, 0);
      expect(engine.canUndo, isFalse);
      final (placed, _) = engine.place(state, TraySlot.left, 0, 0);
      engine.preview(placed, TraySlot.middle, 0, 1);
      expect(engine.undo(), state);
    });

    test('rejects like place', () {
      final state = stateOf(_almostRow, left: piece(PieceShape.o2, amber));
      final (same, result) = GameEngine().preview(state, TraySlot.left, 6, 0);
      expect(identical(same, state), isTrue);
      expect(result.rejection, PlacementRejection.occupied);
      expect(
        GameEngine().preview(state, TraySlot.middle, 0, 0).$2.rejection,
        PlacementRejection.emptySlot,
      );
      expect(
        GameEngine()
            .preview(state.copyWith(isOver: true), TraySlot.left, 0, 0)
            .$2
            .rejection,
        PlacementRejection.gameOver,
      );
    });
  });
}
