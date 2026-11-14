import 'dart:convert';

import '../config/game_config.dart';
import '../engine/game_engine.dart';
import '../engine/game_state.dart';
import '../engine/resolution_result.dart';
import '../model/board_state.dart';
import '../model/cell.dart';
import '../model/chroma_color.dart';
import '../model/piece.dart';
import '../model/piece_shape.dart';
import '../model/tray.dart';

/// The two bot strategies (BUILD_PLAN P1.7).
enum BotKind {
  /// Maximizes the immediate score of the move; ties go to the first move
  /// in (slot, row, col) scan order.
  greedy,

  /// Immediate score plus board-health and color features ([BotWeights]).
  heuristic,
}

/// Weights of the heuristic bot's evaluation (P1.7). Each feature is
/// measured on the board after the move (see [BotPlayer.features]).
///
/// The **color weights** ([colorWeightNames]: [gems], [nearGem3],
/// [nearGem2], [linePurity]) are the only features that look at colors;
/// [withoutColor] sets them to 0 for the S06b "color must be strategy"
/// comparison. The immediate [score] still includes purity points, because
/// the rules pay them whatever the bot intends.
///
/// The defaults were calibrated in S06 (D028): the first draft's heavier
/// near-Gem weights made the bot scatter pieces and lose to `greedy`.
/// [nearGem2] stays a feature, with weight 0 by default.
final class BotWeights {
  const BotWeights({
    this.score = 1,
    this.emptyCells = 3,
    this.holes = -25,
    this.probeFit = 12,
    this.deadTrayPieces = -400,
    this.gems = 30,
    this.nearGem3 = 8,
    this.nearGem2 = 0,
    this.linePurity = 3,
  });

  /// Builds weights from a `{name: value}` map (CLI overrides); missing
  /// names keep their defaults.
  factory BotWeights.fromJson(Map<String, Object?> json) {
    const d = BotWeights();
    double v(String name, double fallback) =>
        (json[name] as num?)?.toDouble() ?? fallback;
    return BotWeights(
      score: v('score', d.score),
      emptyCells: v('emptyCells', d.emptyCells),
      holes: v('holes', d.holes),
      probeFit: v('probeFit', d.probeFit),
      deadTrayPieces: v('deadTrayPieces', d.deadTrayPieces),
      gems: v('gems', d.gems),
      nearGem3: v('nearGem3', d.nearGem3),
      nearGem2: v('nearGem2', d.nearGem2),
      linePurity: v('linePurity', d.linePurity),
    );
  }

  /// Per point of immediate score (the turn's `Scored` total).
  final double score;

  /// Per empty cell.
  final double emptyCells;

  /// Per isolated hole: an empty cell with no empty orthogonal neighbor.
  final double holes;

  /// Per T3 probe shape ([BotPlayer.probeShapes]) that still fits.
  final double probeFit;

  /// Per remaining tray piece that no longer fits anywhere.
  final double deadTrayPieces;

  /// Color: per Gem on the board.
  final double gems;

  /// Color: per 2×2 window with 3 same-color blocks and 1 empty cell (one
  /// more placement of that color fuses a Gem).
  final double nearGem3;

  /// Color: per 2×2 window with 2 same-color blocks and 2 empty cells.
  final double nearGem2;

  /// Color: per near-complete line (5–7 cells filled), `(m − 4)²` where `m`
  /// is its largest same-color count (0 when m ≤ 4).
  final double linePurity;

  /// The names of the color weights.
  static const List<String> colorWeightNames = [
    'gems',
    'nearGem3',
    'nearGem2',
    'linePurity',
  ];

  /// The same weights with every color weight set to 0.
  BotWeights withoutColor() => BotWeights(
    score: score,
    emptyCells: emptyCells,
    holes: holes,
    probeFit: probeFit,
    deadTrayPieces: deadTrayPieces,
    gems: 0,
    nearGem3: 0,
    nearGem2: 0,
    linePurity: 0,
  );

  /// True when any color weight is non-zero.
  bool get usesColor =>
      gems != 0 || nearGem3 != 0 || nearGem2 != 0 || linePurity != 0;

  Map<String, double> toJson() => {
    'score': score,
    'emptyCells': emptyCells,
    'holes': holes,
    'probeFit': probeFit,
    'deadTrayPieces': deadTrayPieces,
    'gems': gems,
    'nearGem3': nearGem3,
    'nearGem2': nearGem2,
    'linePurity': linePurity,
  };

  @override
  String toString() => 'BotWeights(${toJson()})';
}

/// The feature values of one evaluated move (see [BotWeights]).
final class BotFeatures {
  const BotFeatures({
    required this.score,
    required this.emptyCells,
    required this.holes,
    required this.probeFit,
    required this.deadTrayPieces,
    required this.gems,
    required this.nearGem3,
    required this.nearGem2,
    required this.linePurity,
  });

  final int score;
  final int emptyCells;
  final int holes;
  final int probeFit;
  final int deadTrayPieces;
  final int gems;
  final int nearGem3;
  final int nearGem2;
  final int linePurity;

  /// The weighted sum.
  double valueFor(BotWeights w) =>
      w.score * score +
      w.emptyCells * emptyCells +
      w.holes * holes +
      w.probeFit * probeFit +
      w.deadTrayPieces * deadTrayPieces +
      w.gems * gems +
      w.nearGem3 * nearGem3 +
      w.nearGem2 * nearGem2 +
      w.linePurity * linePurity;
}

/// A chosen move: play [slot] with its top-left at ([row], [col]).
final class BotMove {
  const BotMove(this.slot, this.row, this.col, this.value);

  final TraySlot slot;
  final int row;
  final int col;

  /// The evaluation that won (score for greedy, weighted sum for heuristic).
  final double value;

  Map<String, Object?> toJson() => {'slot': slot.name, 'row': row, 'col': col};

  @override
  String toString() => 'BotMove(${slot.name} @ $row,$col = $value)';
}

/// One played turn of a [BotRun].
final class BotTurn {
  const BotTurn(this.move, this.result, [this.after]);

  final BotMove move;
  final ResolutionResult result;

  /// The state after the move (only when the run kept states).
  final GameState? after;
}

/// A whole bot game: the start state, every turn and the final state.
final class BotRun {
  const BotRun({
    required this.seed,
    required this.initial,
    required this.turns,
    required this.last,
  });

  final int seed;
  final GameState initial;
  final List<BotTurn> turns;
  final GameState last;

  /// Placements made.
  int get placements => turns.length;

  /// The run's event log: the start state, then each move and its events.
  /// Same seed and same moves ⇒ the same log (§8.4). The JSON is canonical
  /// across platforms: whole-number doubles (a score breakdown's `1.0`
  /// multiplier, `80.0` line points) are written as ints, because the VM
  /// prints `1.0` where dart2js prints `1` (D027).
  String get eventLog => const JsonEncoder().convert(
    canonicalJson({
      'seed': seed,
      'start': initial.toJson(),
      'turns': [
        for (final t in turns)
          {'move': t.move.toJson(), 'result': t.result.toJson()},
      ],
    }),
  );

  /// [json] with every whole-number `double` replaced by its `int`, in
  /// nested maps and lists (see [eventLog]).
  static Object? canonicalJson(Object? json) => switch (json) {
    final double d when d.isFinite && d == d.truncateToDouble() => d.toInt(),
    final Map<String, Object?> m => {
      for (final e in m.entries) e.key: canonicalJson(e.value),
    },
    final List<Object?> l => [for (final v in l) canonicalJson(v)],
    _ => json,
  };

  /// 32-bit FNV-1a of the UTF-8 [eventLog] as 8 hex digits. Computed with
  /// exact arithmetic below 2^53, so the VM and dart2js agree (D014).
  String get eventLogHash => fnv1a32(eventLog);

  /// 32-bit FNV-1a of [text]'s UTF-8 bytes, as 8 lower-case hex digits.
  static String fnv1a32(String text) {
    var h = 0x811c9dc5;
    for (final byte in utf8.encode(text)) {
      final low = h % 256;
      h = h - low + (low ^ byte);
      // h × 16777619 mod 2^32, split so no product exceeds 2^53.
      final hi = h ~/ 65536;
      final lo = h % 65536;
      h = (lo * 16777619 + ((hi * 16777619) % 65536) * 65536) % 0x100000000;
    }
    return h.toRadixString(16).padLeft(8, '0');
  }
}

/// A rules bot (BUILD_PLAN P1.7) that plays whole runs through
/// [GameEngine], for the rules simulation (S06b), determinism tests and
/// attract mode. Pure and deterministic: it uses no randomness of its own.
final class BotPlayer {
  /// Best immediate score; ties go to the first (slot, row, col).
  BotPlayer.greedy({GameConfig config = const GameConfig()})
    : kind = BotKind.greedy,
      weights = const BotWeights(),
      engine = GameEngine(config: config);

  /// Weighted immediate score and board features ([weights]).
  BotPlayer.heuristic({
    GameConfig config = const GameConfig(),
    this.weights = const BotWeights(),
  }) : kind = BotKind.heuristic,
       engine = GameEngine(config: config);

  final BotKind kind;
  final BotWeights weights;

  /// The engine the bot plays (and previews moves) with.
  final GameEngine engine;

  /// The T3 probe set: shapes whose fit measures open space.
  static final List<PieceShape> probeShapes = PieceShape.ofTier(PieceTier.t3);

  /// The best legal move in [state], or null when there is none.
  /// Candidates are scanned slot by slot (left to right), then row-major;
  /// only a strictly better value replaces the current best, so ties keep
  /// the earliest move. A slot holding the same piece as an earlier slot is
  /// skipped (its moves would tie).
  BotMove? chooseMove(GameState state) {
    if (state.isOver) return null;
    BotMove? best;
    final seen = <Piece>[];
    for (final slot in state.tray.occupiedSlots) {
      final piece = state.tray[slot]!;
      if (seen.contains(piece)) continue;
      seen.add(piece);
      final shape = piece.shape;
      for (var r = 0; r <= GameConfig.boardSize - shape.height; r++) {
        for (var c = 0; c <= GameConfig.boardSize - shape.width; c++) {
          if (!GameEngine.canPlace(state.board, shape, r, c)) continue;
          final (after, _) = engine.preview(state, slot, r, c);
          final gained = (after.score - state.score).toDouble();
          final value = kind == BotKind.greedy
              ? gained
              : features(
                  after,
                  gained: after.score - state.score,
                ).valueFor(weights);
          if (best == null || value > best.value) {
            best = BotMove(slot, r, c, value);
          }
        }
      }
    }
    return best;
  }

  /// The heuristic features of [after] (a previewed state; its tray holds
  /// the pieces still to play this round) for a move that scored [gained].
  static BotFeatures features(GameState after, {required int gained}) {
    const n = GameConfig.boardSize;
    final board = after.board;
    final cells = board.cells;

    var empty = 0;
    var holes = 0;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (!cells[r * n + c].isEmpty) continue;
        empty++;
        final open =
            (r > 0 && cells[(r - 1) * n + c].isEmpty) ||
            (r < n - 1 && cells[(r + 1) * n + c].isEmpty) ||
            (c > 0 && cells[r * n + c - 1].isEmpty) ||
            (c < n - 1 && cells[r * n + c + 1].isEmpty);
        if (!open) holes++;
      }
    }

    var probeFit = 0;
    for (final shape in probeShapes) {
      if (GameEngine.fitsAnywhere(board, shape)) probeFit++;
    }

    var dead = 0;
    for (final piece in after.tray.pieces) {
      if (!GameEngine.fitsAnywhere(board, piece.shape)) dead++;
    }

    final (near3, near2) = _nearGems(cells);

    return BotFeatures(
      score: gained,
      emptyCells: empty,
      holes: holes,
      probeFit: probeFit,
      deadTrayPieces: dead,
      gems: board.gems.length,
      nearGem3: near3,
      nearGem2: near2,
      linePurity: _linePurity(board),
    );
  }

  /// 2×2 windows with 3 same-color blocks + 1 empty, and with 2 same-color
  /// blocks + 2 empty (gem cells don't count: they can't fuse again).
  /// These are exactly the same-color near-completes that involve two
  /// placements (S06 step 3): the empty cells can only be filled by a later
  /// placement, which always differs from the blocks already there, so
  /// completing any counted window satisfies the Gem Fusion rule (§2.4
  /// step 4).
  static (int, int) _nearGems(List<Cell> cells) {
    const n = GameConfig.boardSize;
    var near3 = 0;
    var near2 = 0;
    for (var r = 0; r < n - 1; r++) {
      for (var c = 0; c < n - 1; c++) {
        var empty = 0;
        ChromaColor? color;
        var same = 0;
        var mixed = false;
        for (final i in [
          r * n + c,
          r * n + c + 1,
          (r + 1) * n + c,
          (r + 1) * n + c + 1,
        ]) {
          final cell = cells[i];
          if (cell.isEmpty) {
            empty++;
          } else if (cell.kind == CellKind.block &&
              (color == null || cell.color == color)) {
            color = cell.color;
            same++;
          } else {
            mixed = true;
          }
        }
        if (mixed) continue;
        if (same == 3 && empty == 1) near3++;
        if (same == 2 && empty == 2) near2++;
      }
    }
    return (near3, near2);
  }

  /// Σ over lines with 5–7 filled cells of `(m − 4)²`, m = the line's
  /// largest same-color count (block and gem cells), when m > 4.
  static int _linePurity(BoardState board) {
    var total = 0;
    void line(List<Cell> cells) {
      var filled = 0;
      final counts = List<int>.filled(ChromaColor.values.length, 0);
      for (final cell in cells) {
        if (cell.isEmpty) continue;
        filled++;
        final color = cell.color;
        if (color != null) counts[color.index]++;
      }
      if (filled < 5 || filled == GameConfig.boardSize) return;
      var m = 0;
      for (final k in counts) {
        if (k > m) m = k;
      }
      if (m > 4) total += (m - 4) * (m - 4);
    }

    board.rows.forEach(line);
    board.columns.forEach(line);
    return total;
  }

  /// Plays a whole run from [GameEngine.newGame] with [seed] until game
  /// over or [maxTurns] placements. With [keepStates], every [BotTurn]
  /// also holds the state after it.
  BotRun play({
    required int seed,
    BoardState? board,
    GameMode mode = GameMode.classic,
    int maxTurns = 5000,
    bool keepStates = false,
  }) {
    final initial = engine.newGame(seed: seed, board: board, mode: mode);
    var state = initial;
    final turns = <BotTurn>[];
    while (!state.isOver && turns.length < maxTurns) {
      final move = chooseMove(state);
      if (move == null) break;
      final (next, result) = engine.place(state, move.slot, move.row, move.col);
      turns.add(BotTurn(move, result, keepStates ? next : null));
      state = next;
    }
    engine.clearUndo();
    return BotRun(seed: seed, initial: initial, turns: turns, last: state);
  }
}
