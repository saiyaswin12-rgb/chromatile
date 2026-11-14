import '../config/game_config.dart';
import '../engine/game_engine.dart';
import '../model/board_state.dart';
import '../model/chroma_color.dart';
import '../model/piece.dart';
import '../model/piece_shape.dart';
import '../model/tray.dart';
import 'rng.dart';

/// One deal from [PieceGenerator.deal]: the new [tray] plus how the mercy
/// rule got there (the simulator reports the re-roll rate, P1.10).
final class Deal {
  const Deal({
    required this.tray,
    required this.rerolls,
    required this.allFit,
    required this.anyFit,
  });

  /// The 3 dealt pieces; the Prism Piece, if any, is in [TraySlot.right].
  final Tray tray;

  /// Whole-deal re-rolls used (0 … [GameConfig.mercyRerolls]).
  final int rerolls;

  /// Every piece in [tray] fits the board on its own.
  final bool allFit;

  /// At least one piece in [tray] fits the board.
  final bool anyFit;
}

/// The seeded piece generator (BUILD_PLAN §2.8). It only consumes the [Rng]
/// it is given, so a seed always produces the same game.
///
/// One attempt draws, for each colored slot in order: a tier (weights by
/// score band), a shape (uniform within the tier), whether the color is
/// board-biased (`colorBiasProbability`), then the color. The mercy rule
/// re-rolls the whole deal up to `mercyRerolls` times until at least one
/// piece fits; below `allFitScoreLimit`, until all 3 fit, falling back to
/// the first attempt in which at least one fits (D025). The Prism Piece
/// counts as one of the 3 pieces in both checks.
final class PieceGenerator {
  const PieceGenerator([this.config = const GameConfig()]);

  final GameConfig config;

  /// Deals 3 pieces for [board] at [score]. With [prism], the right slot
  /// holds the Prism Piece (§2.4 step 11) and only 2 pieces are drawn.
  Deal deal(
    Rng rng,
    BoardState board, {
    required int score,
    bool prism = false,
  }) {
    final weights = config.tierBandFor(score).weights;
    final needAllFit = score < config.allFitScoreLimit;
    final counts = board.colorCounts;
    final colorWeights = [
      for (final color in ChromaColor.values)
        (counts[color]! + config.colorBiasSmoothing).toDouble(),
    ];
    final fits = <PieceShape, bool>{};
    bool fitsBoard(PieceShape shape) =>
        fits[shape] ??= GameEngine.fitsAnywhere(board, shape);

    List<Piece>? firstAnyFit;
    late List<Piece> pieces;
    for (var attempt = 0; attempt <= config.mercyRerolls; attempt++) {
      pieces = _attempt(rng, weights, colorWeights, prism: prism);
      final fitCount = pieces.where((p) => fitsBoard(p.shape)).length;
      if (fitCount == pieces.length) {
        return Deal(
          tray: Tray(pieces),
          rerolls: attempt,
          allFit: true,
          anyFit: true,
        );
      }
      if (fitCount > 0) {
        if (!needAllFit) {
          return Deal(
            tray: Tray(pieces),
            rerolls: attempt,
            allFit: false,
            anyFit: true,
          );
        }
        firstAnyFit ??= pieces;
      }
    }
    // Out of re-rolls. In the all-fit band, fall back to the "at least 1"
    // rule; otherwise no attempt had a fitting piece (the run will end).
    if (firstAnyFit != null) {
      return Deal(
        tray: Tray(firstAnyFit),
        rerolls: config.mercyRerolls,
        allFit: false,
        anyFit: true,
      );
    }
    return Deal(
      tray: Tray(pieces),
      rerolls: config.mercyRerolls,
      allFit: false,
      anyFit: false,
    );
  }

  /// One un-checked deal attempt: 3 pieces in slot order.
  List<Piece> _attempt(
    Rng rng,
    List<double> tierWeights,
    List<double> colorWeights, {
    required bool prism,
  }) {
    final colored = prism ? GameConfig.traySize - 1 : GameConfig.traySize;
    final pieces = <Piece>[];
    for (var i = 0; i < colored; i++) {
      final tier = PieceTier.values[rng.weightedIndex(tierWeights)];
      final shapes = PieceShape.ofTier(tier);
      final shape = shapes[rng.nextInt(shapes.length)];
      // No deal may have all 3 pieces in one color: when the first two
      // match, the last color is drawn (biased or uniform, as usual) with
      // that color's weight set to 0 (D026).
      ChromaColor? excluded;
      if (i == GameConfig.traySize - 1 && pieces[0].color == pieces[1].color) {
        excluded = pieces[0].color;
      }
      pieces.add(Piece(shape, _color(rng, colorWeights, excluded)));
    }
    if (prism) pieces.add(const Piece.prism());
    return pieces;
  }

  /// With probability `colorBiasProbability`, a color weighted by its board
  /// count + `colorBiasSmoothing`; otherwise a uniform color. [excluded]
  /// gets weight 0.
  ChromaColor _color(
    Rng rng,
    List<double> boardWeights,
    ChromaColor? excluded,
  ) {
    final biased = rng.nextDouble() < config.colorBiasProbability;
    final weights = [
      for (final color in ChromaColor.values)
        color == excluded ? 0.0 : (biased ? boardWeights[color.index] : 1.0),
    ];
    return ChromaColor.values[rng.weightedIndex(weights)];
  }

  /// The Daily Puzzle seed for [date]'s calendar day: `yyyymmdd` (§2.9).
  static int dailySeed(DateTime date) =>
      date.year * 10000 + date.month * 100 + date.day;
}
