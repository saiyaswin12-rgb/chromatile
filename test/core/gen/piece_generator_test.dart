// PieceGenerator tests (S06 step 4, BUILD_PLAN §2.8, §2.9).
//
// The mercy-rule tests use a test-side reference of the documented draw
// order (`_drawAttempts`): it draws the 21 candidate deals from a copy of
// the Rng, and the rules of §2.8 are then checked against those candidates
// directly, so "the mercy rule is never violated" is proved deal by deal,
// not only statistically.
import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

const GameConfig _config = GameConfig();
const PieceGenerator _gen = PieceGenerator();

/// Scores that cover every band and both band edges.
const List<int> _scores = [0, 700, 1499, 1500, 3000, 4999, 5000, 25000];

/// A random board: a fill density in [0, 0.92), then each cell is filled
/// with that probability (mostly colored blocks, some ice and stone).
BoardState _randomBoard(Rng rng) {
  final density = rng.nextDouble() * 0.92;
  return BoardState.fromCells([
    for (var i = 0; i < GameConfig.cellCount; i++)
      if (rng.nextDouble() >= density)
        const Cell.empty()
      else
        switch (rng.nextInt(20)) {
          0 => const Cell.ice(),
          1 => const Cell.stone(),
          2 => const Cell.stoneCracked(),
          _ => Cell.block(
            ChromaColor.values[rng.nextInt(ChromaColor.values.length)],
            placementId: 0,
          ),
        },
  ]);
}

/// The 1 + mercyRerolls candidate deals for one call, drawn exactly as
/// `PieceGenerator` documents: per colored slot a tier, a shape, the bias
/// coin, then the color (the 3rd color excluding the first two's color when
/// they match).
List<List<Piece>> _drawAttempts(
  Rng rng,
  BoardState board, {
  required int score,
  required bool prism,
}) {
  final tierWeights = _config.tierBandFor(score).weights;
  final counts = board.colorCounts;
  final colored = prism ? 2 : 3;
  return [
    for (var a = 0; a <= _config.mercyRerolls; a++)
      () {
        final pieces = <Piece>[];
        for (var i = 0; i < colored; i++) {
          final tier = PieceTier.values[rng.weightedIndex(tierWeights)];
          final shapes = PieceShape.ofTier(tier);
          final shape = shapes[rng.nextInt(shapes.length)];
          final excluded = i == 2 && pieces[0].color == pieces[1].color
              ? pieces[0].color
              : null;
          final biased = rng.nextDouble() < _config.colorBiasProbability;
          final weights = [
            for (final c in ChromaColor.values)
              c == excluded
                  ? 0.0
                  : biased
                  ? (counts[c]! + _config.colorBiasSmoothing).toDouble()
                  : 1.0,
          ];
          pieces.add(
            Piece(shape, ChromaColor.values[rng.weightedIndex(weights)]),
          );
        }
        if (prism) pieces.add(const Piece.prism());
        return pieces;
      }(),
  ];
}

int _fitCount(BoardState board, List<Piece> pieces) =>
    pieces.where((p) => GameEngine.fitsAnywhere(board, p.shape)).length;

/// A board where only `mono` fits: every cell is filled except a
/// checkerboard-free set of isolated cells.
BoardState _onlyMonoFits() {
  const isolated = {(0, 0), (2, 3), (4, 6), (6, 1), (7, 5)};
  return BoardState.fromCells([
    for (var r = 0; r < GameConfig.boardSize; r++)
      for (var c = 0; c < GameConfig.boardSize; c++)
        isolated.contains((r, c)) ? const Cell.empty() : const Cell.stone(),
  ]);
}

BoardState _fullBoard() =>
    BoardState.fromCells(List.filled(GameConfig.cellCount, const Cell.stone()));

/// 30 ember blocks in the top half (rows 0–2 and 6 cells of row 3); the
/// bottom half is empty, so every shape fits.
BoardState _emberHeavy() => BoardState.fromCells([
  for (var i = 0; i < GameConfig.cellCount; i++)
    i < 30
        ? const Cell.block(ChromaColor.ember, placementId: 0)
        : const Cell.empty(),
]);

void main() {
  group('PieceGenerator mercy rule (§2.8)', () {
    test('never violated over 5,000 deals on random boards', () {
      final boards = Rng(2026);
      final rng = Rng(11);
      var rerolled = 0;
      var noFit = 0;
      var fallbacks = 0;
      for (var n = 0; n < 5000; n++) {
        final board = _randomBoard(boards);
        final score = _scores[n % _scores.length];
        final prism = n % 5 == 0;
        final attempts = _drawAttempts(
          Rng.fromState(rng.state),
          board,
          score: score,
          prism: prism,
        );
        final deal = _gen.deal(rng, board, score: score, prism: prism);
        final got = deal.tray.slots;
        final fits = [for (final a in attempts) _fitCount(board, a)];
        final allFitIndex = fits.indexWhere((f) => f == 3);
        final anyFitIndex = fits.indexWhere((f) => f > 0);
        final reason =
            'deal $n (score $score, prism $prism)\n'
            '${board.toAscii()}';

        if (score < _config.allFitScoreLimit) {
          // All 3 must fit individually; the first such candidate wins.
          if (allFitIndex >= 0) {
            expect(got, attempts[allFitIndex], reason: reason);
            expect(deal.rerolls, allFitIndex, reason: reason);
            expect(deal.allFit, isTrue, reason: reason);
          } else if (anyFitIndex >= 0) {
            // 20 re-rolls failed: fall back to the "at least 1" rule.
            expect(got, attempts[anyFitIndex], reason: reason);
            expect(deal.rerolls, _config.mercyRerolls, reason: reason);
            expect((deal.allFit, deal.anyFit), (false, true), reason: reason);
            fallbacks++;
          } else {
            expect(deal.anyFit, isFalse, reason: reason);
            noFit++;
          }
        } else {
          // At least 1 of the 3 must fit; the first such candidate wins.
          if (anyFitIndex >= 0) {
            expect(got, attempts[anyFitIndex], reason: reason);
            expect(deal.rerolls, anyFitIndex, reason: reason);
            expect(deal.anyFit, isTrue, reason: reason);
            expect(deal.allFit, fits[anyFitIndex] == 3, reason: reason);
          } else {
            expect(deal.anyFit, isFalse, reason: reason);
            noFit++;
          }
        }
        // Whatever the band, the result agrees with the board.
        expect(_fitCount(board, deal.tray.pieces) > 0, deal.anyFit);
        expect(_fitCount(board, deal.tray.pieces) == 3, deal.allFit);
        if (!deal.anyFit) {
          expect(deal.rerolls, _config.mercyRerolls, reason: reason);
          expect(fits.every((f) => f == 0), isTrue, reason: reason);
        }
        if (deal.rerolls > 0) rerolled++;
      }
      // The random boards must actually exercise re-rolls and fallbacks.
      expect(rerolled, greaterThan(500));
      expect(fallbacks, greaterThan(0));
      expect(noFit, lessThan(5000 ~/ 10));
    });

    test('early band always deals 3 fitting pieces when possible', () {
      final boards = Rng(77);
      final rng = Rng(5);
      var checked = 0;
      for (var n = 0; n < 5000; n++) {
        final board = _randomBoard(boards);
        // Per attempt, P(all 3 fit) = q³, where q is the chance one drawn
        // piece fits. With q³ ≥ 0.5, failing all 21 attempts has
        // probability < 5e-7: an all-fit deal is clearly possible.
        final band = _config.tierBandFor(0);
        var q = 0.0;
        for (final tier in PieceTier.values) {
          final shapes = PieceShape.ofTier(tier);
          final fit = shapes.where((s) => GameEngine.fitsAnywhere(board, s));
          q += band.weights[tier.index] * fit.length / shapes.length;
        }
        final deal = _gen.deal(rng, board, score: n % 1500);
        if (q * q * q >= 0.5) {
          checked++;
          expect(deal.allFit, isTrue, reason: board.toAscii());
          for (final p in deal.tray.pieces) {
            expect(GameEngine.fitsAnywhere(board, p.shape), isTrue);
          }
        }
      }
      expect(checked, greaterThan(1000));
    });

    test('an empty board deals 3 fitting pieces with no re-roll', () {
      final rng = Rng(3);
      for (final score in _scores) {
        final deal = _gen.deal(rng, BoardState.empty(), score: score);
        expect((deal.rerolls, deal.allFit, deal.anyFit), (0, true, true));
      }
    });

    test('early band falls back to "at least 1" after 20 re-rolls', () {
      // Only mono fits, so no candidate fits all 3. The fixture is the first
      // seed whose 21 candidates include one with a mono (the seed depends
      // on the tier weights; D055); the deal must be that candidate.
      final board = _onlyMonoFits();
      for (var seed = 1; ; seed++) {
        final attempts = _drawAttempts(
          Rng(seed),
          board,
          score: 0,
          prism: false,
        );
        final first = attempts.indexWhere((a) => _fitCount(board, a) > 0);
        if (first < 0) continue;
        final deal = _gen.deal(Rng(seed), board, score: 0);
        expect(deal.rerolls, _config.mercyRerolls);
        expect((deal.allFit, deal.anyFit), (false, true));
        expect(deal.tray.slots, attempts[first]);
        expect(deal.tray.pieces.map((p) => p.shape), contains(PieceShape.mono));
        break;
      }
    });

    test('above the early band one fitting piece is enough', () {
      // Only mono fits, so most candidates fit nothing and none fits all 3:
      // the deal is the first candidate with one fitting piece.
      final board = _onlyMonoFits();
      var accepted = 0;
      for (var seed = 1; seed <= 50; seed++) {
        final rng = Rng(seed);
        final attempts = _drawAttempts(
          Rng.fromState(rng.state),
          board,
          score: 2000,
          prism: false,
        );
        final first = attempts.indexWhere((a) => _fitCount(board, a) > 0);
        final deal = _gen.deal(rng, board, score: 2000);
        if (first < 0) {
          expect(deal.anyFit, isFalse);
          continue;
        }
        expect(deal.rerolls, first);
        expect(deal.tray.slots, attempts[first]);
        expect((deal.allFit, deal.anyFit), (false, true));
        accepted++;
      }
      expect(accepted, greaterThan(10));
    });

    test('a full board gets no fitting piece after 20 re-rolls', () {
      final deal = _gen.deal(Rng(1), _fullBoard(), score: 3000);
      expect(deal.rerolls, _config.mercyRerolls);
      expect((deal.allFit, deal.anyFit), (false, false));
      expect(deal.tray.pieces, hasLength(3));
    });

    test('the Prism Piece counts as one of the 3 (it fits any empty cell)', () {
      // Only mono fits: with the Prism Piece in the deal, the "at least 1"
      // rule is met on the first attempt.
      final deal = _gen.deal(Rng(4), _onlyMonoFits(), score: 2000, prism: true);
      expect(deal.rerolls, 0);
      expect(deal.anyFit, isTrue);
    });

    test('mercyRerolls comes from GameConfig', () {
      const gen = PieceGenerator(GameConfig(mercyRerolls: 3));
      final deal = gen.deal(Rng(1), _fullBoard(), score: 0);
      expect(deal.rerolls, 3);
    });
  });

  group('PieceGenerator draws (§2.8)', () {
    Map<PieceTier, int> tierCounts(int score, {int deals = 5000}) {
      final rng = Rng(score + 1);
      final counts = {for (final t in PieceTier.values) t: 0};
      for (var n = 0; n < deals; n++) {
        for (final p
            in _gen.deal(rng, BoardState.empty(), score: score).tray.pieces) {
          counts[p.shape.tier] = counts[p.shape.tier]! + 1;
        }
      }
      return counts;
    }

    for (final (score, t1, t2, t3) in [
      (0, 0.35, 0.45, 0.20),
      (1500, 0.20, 0.45, 0.35),
      (5000, 0.10, 0.45, 0.45),
    ]) {
      test('tier weights at score $score are $t1 / $t2 / $t3', () {
        final counts = tierCounts(score);
        const total = 15000;
        // σ ≤ 0.0041 at 15,000 pieces; ±0.015 is over 3.6σ.
        expect(counts[PieceTier.t1]! / total, closeTo(t1, 0.015));
        expect(counts[PieceTier.t2]! / total, closeTo(t2, 0.015));
        expect(counts[PieceTier.t3]! / total, closeTo(t3, 0.015));
      });
    }

    test('the score band edges pick the next band', () {
      expect(_config.tierBandFor(1499).t3, 0.20);
      expect(_config.tierBandFor(1500).t3, 0.35);
      expect(_config.tierBandFor(4999).t3, 0.35);
      expect(_config.tierBandFor(5000).t3, 0.45);
    });

    test('shapes are uniform within a tier', () {
      final rng = Rng(21);
      final counts = <PieceShape, int>{};
      const deals = 6000;
      for (var n = 0; n < deals; n++) {
        for (final p
            in _gen.deal(rng, BoardState.empty(), score: 5000).tray.pieces) {
          counts[p.shape] = (counts[p.shape] ?? 0) + 1;
        }
      }
      expect(counts.keys.toSet(), PieceShape.all.toSet());
      for (final tier in PieceTier.values) {
        final shapes = PieceShape.ofTier(tier);
        final expected =
            deals *
            3 *
            _config.tierBandFor(5000).weights[tier.index] /
            shapes.length;
        for (final s in shapes) {
          expect(
            counts[s]! / expected,
            closeTo(1, 0.2),
            reason: '${s.id}: ${counts[s]} vs $expected',
          );
        }
      }
    });

    Map<ChromaColor, double> colorShares(
      BoardState board, {
      GameConfig config = _config,
      int deals = 5000,
    }) {
      final gen = PieceGenerator(config);
      final rng = Rng(31);
      final counts = {for (final c in ChromaColor.values) c: 0};
      for (var n = 0; n < deals; n++) {
        final deal = gen.deal(rng, board, score: 0);
        for (final p in deal.tray.pieces) {
          counts[p.color!] = counts[p.color!]! + 1;
        }
      }
      return {for (final e in counts.entries) e.key: e.value / (deals * 3)};
    }

    test('colors are uniform on an empty board', () {
      for (final share in colorShares(BoardState.empty()).values) {
        expect(share, closeTo(0.2, 0.015));
      }
    });

    test('color bias leans toward the board colors (+1 smoothing)', () {
      // Bias 0.35 on 30 ember of 30 colored cells: P(ember) is 0.44 for
      // the first two pieces and ≈ 0.358 for the third (no all-same deal),
      // ≈ 0.413 overall.
      final shares = colorShares(_emberHeavy());
      expect(shares[ChromaColor.ember], closeTo(0.413, 0.02));
      for (final c in ChromaColor.values.skip(1)) {
        expect(shares[c], closeTo(0.147, 0.015));
      }
    });

    test('color bias 0 is uniform even on a one-color board', () {
      final shares = colorShares(
        _emberHeavy(),
        config: const GameConfig(colorBiasProbability: 0),
      );
      for (final share in shares.values) {
        expect(share, closeTo(0.2, 0.015));
      }
    });

    test('color bias 1 uses only the board weights (31 : 1 : 1 : 1 : 1)', () {
      final shares = colorShares(
        _emberHeavy(),
        config: const GameConfig(colorBiasProbability: 1),
      );
      // First two pieces 31/35; the third is ember unless the first two
      // were both ember: 31/35 · (1 − (31/35)²) ≈ 0.19.
      expect(
        shares[ChromaColor.ember],
        closeTo((31 / 35 * 2 + 0.19) / 3, 0.02),
      );
    });

    test('no deal has all 3 pieces in the same color', () {
      for (final config in const [
        GameConfig(),
        GameConfig(colorBiasProbability: 1),
      ]) {
        final gen = PieceGenerator(config);
        final boards = Rng(8);
        final rng = Rng(12);
        for (var n = 0; n < 5000; n++) {
          final board = n.isEven ? _emberHeavy() : _randomBoard(boards);
          final colors = {
            for (final p in gen.deal(rng, board, score: 0).tray.pieces) p.color,
          };
          expect(colors.length, greaterThan(1));
        }
      }
    });

    test('with a Prism Piece, the right slot is the Prism Piece', () {
      final rng = Rng(14);
      for (var n = 0; n < 200; n++) {
        final deal = _gen.deal(
          rng,
          BoardState.empty(),
          score: n * 50,
          prism: true,
        );
        expect(deal.tray[TraySlot.right], const Piece.prism());
        expect(deal.tray[TraySlot.left]!.isPrism, isFalse);
        expect(deal.tray[TraySlot.middle]!.isPrism, isFalse);
      }
    });

    test('without a Prism Piece, no slot is the Prism Piece', () {
      final rng = Rng(15);
      for (var n = 0; n < 200; n++) {
        final deal = _gen.deal(rng, BoardState.empty(), score: n * 50);
        expect(deal.tray.pieces.any((p) => p.isPrism), isFalse);
        expect(deal.tray.pieces, hasLength(3));
      }
    });
  });

  group('PieceGenerator determinism (§2.8)', () {
    List<String> dealSequence(int seed) {
      final boards = Rng(99);
      final rng = Rng(seed);
      return [
        for (var n = 0; n < 300; n++)
          () {
            final deal = _gen.deal(
              rng,
              _randomBoard(boards),
              score: _scores[n % _scores.length],
              prism: n % 7 == 0,
            );
            return '${deal.tray.slots} ${deal.rerolls}';
          }(),
      ];
    }

    test('the same seed gives the same deals', () {
      expect(dealSequence(42), dealSequence(42));
    });

    test('different seeds give different deals', () {
      expect(dealSequence(42), isNot(dealSequence(43)));
    });

    test('it consumes only the Rng it is given (no hidden state)', () {
      final board = _emberHeavy();
      final a = Rng(6);
      final first = _gen.deal(a, board, score: 100);
      final b = Rng(6);
      // A second generator with the same config, used in between, changes
      // nothing: only the Rng carries state.
      const PieceGenerator().deal(Rng(1), board, score: 100);
      final second = _gen.deal(b, board, score: 100);
      expect(second.tray.slots, first.tray.slots);
      expect(b.state, a.state);
    });

    test('Daily seed is yyyymmdd (§2.9)', () {
      expect(PieceGenerator.dailySeed(DateTime(2026, 11, 13)), 20261113);
      expect(PieceGenerator.dailySeed(DateTime(2027, 1, 5, 23, 59)), 20270105);
      expect(PieceGenerator.dailySeed(DateTime.utc(2026, 12, 31)), 20261231);
    });

    test('everyone gets the same Daily game from the same date', () {
      final seed = PieceGenerator.dailySeed(DateTime(2026, 11, 13));
      expect(
        GameEngine().newGame(seed: seed, mode: GameMode.daily),
        GameEngine().newGame(seed: seed, mode: GameMode.daily),
      );
    });
  });
}
