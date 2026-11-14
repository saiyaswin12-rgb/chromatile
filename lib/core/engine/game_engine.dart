import '../config/game_config.dart';
import '../gen/piece_generator.dart';
import '../model/board_state.dart';
import '../model/cell.dart';
import '../model/chroma_color.dart';
import '../model/gem.dart';
import '../model/piece.dart';
import '../model/piece_shape.dart';
import '../model/tray.dart';
import 'game_event.dart';
import 'game_state.dart';
import 'prism_meter.dart';
import 'prism_piece.dart';
import 'resolution_result.dart';
import 'score_calculator.dart';
import 'streak_tracker.dart';

/// The rules engine (BUILD_PLAN §2.4, §8.4): turns a [GameState] and a move
/// into the next state plus the ordered [ResolutionResult] event list.
///
/// Pure and deterministic: the same state and move always give the same
/// result. The VFX layer only plays the events back.
///
/// Holds one piece of state of its own: the undo snapshot (§2.10).
final class GameEngine {
  GameEngine({this.config = const GameConfig()})
    : _scorer = ScoreCalculator(config),
      _streak = StreakTracker(config),
      _meter = PrismMeter(config),
      generator = PieceGenerator(config);

  final GameConfig config;
  final ScoreCalculator _scorer;
  final StreakTracker _streak;
  final PrismMeter _meter;

  /// Deals every tray (§2.8), from the state's own [Rng].
  final PieceGenerator generator;

  /// A new run seeded by [seed] (for the Daily Puzzle,
  /// `PieceGenerator.dailySeed`), with its first tray dealt by [generator]
  /// on [board] (empty for Classic, a preset for Journey). If no dealt piece
  /// fits [board], the run starts over (the §2.4 step 12 check).
  GameState newGame({
    required int seed,
    BoardState? board,
    int best = 0,
    GameMode mode = GameMode.classic,
  }) {
    final start = GameState.start(
      tray: Tray.empty(),
      seed: seed,
      board: board,
      best: best,
      mode: mode,
    );
    final rng = start.rng;
    final deal = generator.deal(rng, start.board, score: 0);
    return start.copyWith(
      tray: deal.tray,
      rngState: rng.state,
      isOver: !deal.anyFit,
    );
  }

  /// The board cells [shape] covers when its bounding box's top-left is at
  /// ([row], [col]), in the shape's row-major cell order. Cells may lie off
  /// the board; see [validate].
  static List<(int, int)> footprint(PieceShape shape, int row, int col) => [
    for (final o in shape.cells) (row + o.row, col + o.col),
  ];

  /// §2.4 step 1 for [shape] anchored at ([row], [col]) on [board]: null
  /// when every target cell is on the board and `empty`, otherwise the
  /// reason it can't go there.
  static PlacementRejection? validate(
    BoardState board,
    PieceShape shape,
    int row,
    int col,
  ) {
    for (final (r, c) in footprint(shape, row, col)) {
      if (!BoardState.inBounds(r, c)) return PlacementRejection.outOfBounds;
    }
    for (final (r, c) in footprint(shape, row, col)) {
      if (!board.cellAt(r, c).isEmpty) return PlacementRejection.occupied;
    }
    return null;
  }

  /// True when [shape] fits at ([row], [col]) on [board].
  static bool canPlace(BoardState board, PieceShape shape, int row, int col) =>
      validate(board, shape, row, col) == null;

  /// What [cell] becomes when a clear hits it (§2.4 step 6): `block`, `gem`
  /// and `ice` → `empty`, `stone` → `stoneCracked`, `stoneCracked` →
  /// `empty`. Null for an `empty` cell (nothing to clear).
  static Cell? clearResult(Cell cell) => switch (cell.kind) {
    CellKind.empty => null,
    CellKind.block || CellKind.gem || CellKind.ice => const Cell.empty(),
    CellKind.stone => const Cell.stoneCracked(),
    CellKind.stoneCracked => const Cell.empty(),
  };

  /// Plays the piece in [slot] with its bounding box's top-left at ([row],
  /// [col]) and resolves the turn in §2.4 order.
  ///
  /// A rejected move returns [state] itself and a rejected result with no
  /// events.
  (GameState, ResolutionResult) place(
    GameState state,
    TraySlot slot,
    int row,
    int col,
  ) => _resolve(state, slot, row, col, preview: false);

  /// Resolves the move like [place] through step 10 and removes the piece
  /// from the tray, but stops there: no deal (step 11), no game over check
  /// (step 12), no generator use and no undo snapshot. For the bots and the
  /// drag preview, which evaluate many moves per turn.
  (GameState, ResolutionResult) preview(
    GameState state,
    TraySlot slot,
    int row,
    int col,
  ) => _resolve(state, slot, row, col, preview: true);

  (GameState, ResolutionResult) _resolve(
    GameState state,
    TraySlot slot,
    int row,
    int col, {
    required bool preview,
  }) {
    if (state.isOver) {
      return (
        state,
        const ResolutionResult.rejected(PlacementRejection.gameOver),
      );
    }
    final piece = state.tray[slot];
    if (piece == null) {
      return (
        state,
        const ResolutionResult.rejected(PlacementRejection.emptySlot),
      );
    }

    // §2.4 step 1 — Validate: every target cell inside the board and
    // `empty`; otherwise reject without changing state.
    final rejection = validate(state.board, piece.shape, row, col);
    if (rejection != null) {
      return (state, ResolutionResult.rejected(rejection));
    }
    final turn = _Turn(state.board, state.nextGemId);

    // The Prism Piece's color is its row's majority color (§2.6), decided
    // from the row before placement so step 2 can write it directly.
    final color = piece.isPrism
        ? PrismPiece.colorFor(state.board.row(row))
        : piece.color!;

    // §2.4 step 2 — Place: write the cells as `block` with the piece's
    // color and a new placementId (§2.1).
    turn.place(slot, piece, row, col, color, placementId: state.turn + 1);

    // §2.4 step 3 — Prism recolor: if the piece is a Prism Piece, every
    // `block` in its row takes its color; gems keep theirs (§2.6).
    if (piece.isPrism) turn.recolorRow(row, col, color);

    // §2.4 step 4 — Gem Fusion.
    turn.fuse();

    // §2.4 step 5 — Line detection.
    final lines = turn.detectLines();

    // §2.4 step 6 — Clear.
    final gemsHit = turn.clearLines(lines);

    // §2.4 step 7 — Gem Burst.
    final burstDepths = turn.burst(gemsHit);

    final board = BoardState.fromCells(turn.cells);

    // §2.4 step 9 runs before step 8's multiplier is chosen: the streak
    // multiplier uses the streak *after* this turn's update (§2.5).
    final streak = _streak.update(
      streak: state.streak,
      miss: state.miss,
      cleared: lines.isNotEmpty,
    );

    // §2.4 step 8 — Score (§2.5).
    final breakdown = _scorer.score(
      cellsPlaced: piece.shape.cellCount,
      linePurities: [for (final l in lines) l.purity],
      burstDepths: burstDepths,
      cellsClearedByBursts: turn.cellsClearedByBursts,
      pristine: board.isEmpty,
      streak: streak.streak,
    );
    final score = state.score + breakdown.total;
    turn.events.add(Scored(breakdown: breakdown, total: score));

    // §2.4 step 9 — Streak update (§2.7).
    turn.events.add(
      StreakChanged(from: state.streak, to: streak.streak, miss: streak.miss),
    );

    // §2.4 step 10 — Prism Meter: +1 per Prism line, +1 if a Gem burst,
    // +1 if step 6 cleared 3+ lines; at 3, set prismPending and subtract 3.
    final charge = _meter.chargeFor(
      prismLines: lines.where((l) => l.isPrism).length,
      gemsBurst: burstDepths.length,
      linesCleared: lines.length,
    );
    final meter = _meter.apply(
      meter: state.meter,
      prismPending: state.prismPending,
      charge: charge,
    );
    if (charge > 0 || meter.filled) {
      turn.events.add(
        MeterChanged(
          from: state.meter,
          to: meter.meter,
          charge: charge,
          filled: meter.filled,
        ),
      );
    }

    // §2.4 step 11 — Tray: remove the placed piece; if the tray is empty,
    // deal 3 new pieces, the 3rd being the Prism Piece if prismPending.
    var tray = state.tray.without(slot);
    var prismPending = meter.prismPending;
    var rngState = state.rngState;
    if (tray.isEmpty && !preview) {
      final rng = state.rng;
      final deal = generator.deal(
        rng,
        board,
        score: score,
        prism: prismPending,
      );
      tray = deal.tray;
      prismPending = false;
      rngState = rng.state;
      turn.events.add(Dealt(pieces: tray.pieces, rerolls: deal.rerolls));
    }

    // §2.4 step 12 — Game over check: no remaining tray piece fits.
    final isOver =
        !preview && !tray.pieces.any((p) => fitsAnywhere(board, p.shape));
    if (isOver) turn.events.add(GameOver(finalScore: score));

    final next = state.copyWith(
      board: board,
      tray: tray,
      score: score,
      best: score > state.best ? score : state.best,
      streak: streak.streak,
      miss: streak.miss,
      meter: meter.meter,
      prismPending: prismPending,
      rngState: rngState,
      turn: state.turn + 1,
      nextGemId: turn.nextGemId,
      isOver: isOver,
    );
    if (!preview) _undoSnapshot = state;
    return (next, ResolutionResult(turn.events));
  }

  /// True when [shape] fits somewhere on [board] (the step 12 check, also
  /// used by the mercy rule). Allocation-free: the generator and the bots
  /// call it many times per turn.
  static bool fitsAnywhere(BoardState board, PieceShape shape) {
    const n = GameConfig.boardSize;
    final cells = board.cells;
    final offsets = shape.cells;
    for (var r = 0; r <= n - shape.height; r++) {
      for (var c = 0; c <= n - shape.width; c++) {
        var fits = true;
        for (var k = 0; k < offsets.length; k++) {
          final o = offsets[k];
          if (!cells[(r + o.row) * n + c + o.col].isEmpty) {
            fits = false;
            break;
          }
        }
        if (fits) return true;
      }
    }
    return false;
  }

  // ── Undo (§2.10) ──────────────────────────────────────────────────────────

  /// The state before the last accepted placement, until it is used.
  GameState? _undoSnapshot;

  /// True when [undo] would restore a state.
  bool get canUndo => _undoSnapshot != null;

  /// Reverts the last placement completely (board, tray, score, streak,
  /// meter, generator): returns the [GameState] from before it. Undo works
  /// once per placement and can't be chained: a second call before the
  /// next placement returns null (rejected).
  GameState? undo() {
    final snapshot = _undoSnapshot;
    _undoSnapshot = null;
    return snapshot;
  }

  /// Forgets the undo snapshot (a new run, or a state change from outside
  /// [place] such as a power-up).
  void clearUndo() => _undoSnapshot = null;
}

/// Mutable scratch space for resolving one turn. Lives only inside
/// [GameEngine.place]; the result is frozen into a new [BoardState].
final class _Turn {
  _Turn(BoardState board, this.nextGemId) : cells = List.of(board.cells);

  static const int _n = GameConfig.boardSize;

  final List<Cell> cells;
  final List<GameEvent> events = [];
  int nextGemId;

  /// Flat indices cleared this turn (steps 6–7). A cell is cleared at most
  /// once per turn (D016).
  final Set<int> _cleared = {};

  static int _i(int r, int c) => r * _n + c;

  // §2.4 step 2
  void place(
    TraySlot slot,
    Piece piece,
    int row,
    int col,
    ChromaColor color, {
    required int placementId,
  }) {
    final targets = GameEngine.footprint(piece.shape, row, col);
    for (final (r, c) in targets) {
      cells[_i(r, c)] = Cell.block(color, placementId: placementId);
    }
    events.add(
      Placed(
        slot: slot,
        piece: piece,
        row: row,
        col: col,
        cells: targets,
        color: color,
        placementId: placementId,
      ),
    );
  }

  // §2.4 step 3 / §2.6 — The Prism Piece at ([row], [col]) has taken
  // [color]; recolor every `block` cell in its row to that color. Gems keep
  // their color. The recolor never changes a placementId (§2.1).
  void recolorRow(int row, int col, ChromaColor color) {
    final changed = <(int, int)>[];
    for (var c = 0; c < _n; c++) {
      final cell = cells[_i(row, c)];
      if (cell.kind != CellKind.block || cell.color == color) continue;
      cells[_i(row, c)] = cell.recolored(color);
      changed.add((row, c));
    }
    events.add(Recolored(row: row, color: color, cells: changed));
  }

  // §2.4 step 4 — Scan the top-left corners of every 2×2 window, row-major
  // (r 0→6, c 0→6). If all 4 cells are `block` (not gem) with the same color
  // and they come from at least 2 different placements, fuse them into one
  // Gem. Fused cells become gems, so they can't match a later window: the
  // fusion is greedy and non-overlapping. It is not limited to the cells
  // just placed.
  void fuse() {
    for (var r = 0; r < _n - 1; r++) {
      for (var c = 0; c < _n - 1; c++) {
        final window = [_i(r, c), _i(r, c + 1), _i(r + 1, c), _i(r + 1, c + 1)];
        final first = cells[window.first];
        if (first.kind != CellKind.block) continue;
        final sameColorBlocks = window.every(
          (i) =>
              cells[i].kind == CellKind.block && cells[i].color == first.color,
        );
        if (!sameColorBlocks) continue;
        final placementIds = {
          for (final i in window) cells[i].placementId!,
        }.toList()..sort();
        if (placementIds.length < 2) continue;

        final gemId = nextGemId++;
        final color = first.color!;
        for (final i in window) {
          cells[i] = Cell.gem(
            color,
            gemId: gemId,
            placementId: cells[i].placementId,
          );
        }
        events.add(
          Fused(
            gemId: gemId,
            row: r,
            col: c,
            color: color,
            placementIds: placementIds,
          ),
        );
      }
    }
  }

  // §2.4 step 5 — A row or column is full when all 8 cells are non-empty
  // (any kind). Its purity p is the largest number of its cells sharing one
  // ChromaColor (`block` and `gem` count; ice and stone count toward no
  // color); the dominant color has the most cells, ties broken by enum
  // order. A Prism line is exactly a full line with p = 8, so ice or stone
  // in the line disqualifies it.
  List<ClearedLine> detectLines() {
    final lines = <ClearedLine>[];
    for (final axis in LineAxis.values) {
      for (var k = 0; k < _n; k++) {
        final line = [
          for (var j = 0; j < _n; j++)
            cells[axis == LineAxis.row ? _i(k, j) : _i(j, k)],
        ];
        if (!line.every((cell) => cell.isFilled)) continue;
        final (purity, dominant) = _purity(line);
        lines.add(
          ClearedLine(
            axis: axis,
            index: k,
            purity: purity,
            dominantColor: dominant,
          ),
        );
      }
    }
    return lines;
  }

  static (int, ChromaColor?) _purity(List<Cell> line) {
    final counts = List<int>.filled(ChromaColor.values.length, 0);
    for (final cell in line) {
      final color = cell.color;
      if (color != null) counts[color.index]++;
    }
    var best = 0;
    ChromaColor? dominant;
    // Strict `>` keeps the earliest color in enum order on a tie.
    for (final color in ChromaColor.values) {
      if (counts[color.index] > best) {
        best = counts[color.index];
        dominant = color;
      }
    }
    return (best, dominant);
  }

  // §2.4 step 6 — For each full line, clear its cells: `block` and `gem`
  // become `empty`, `ice` becomes `empty`, `stone` becomes `stoneCracked`,
  // `stoneCracked` becomes `empty`. A cell in both a full row and a full
  // column is cleared once.
  //
  // Returns the gems with at least one cell in a cleared line (the first
  // burst wave of step 7), captured before their cells are cleared.
  List<Gem> clearLines(List<ClearedLine> lines) {
    if (lines.isEmpty) return const [];
    final inLines = <int>{
      for (final line in lines)
        for (final (r, c) in line.cells) _i(r, c),
    }.toList()..sort();

    _gemsBeforeClear = {
      for (final gem in BoardState.fromCells(cells).gems) gem.id: gem,
    };
    final hitIds = <int>{
      for (final i in inLines)
        if (cells[i].gemId != null) cells[i].gemId!,
    };

    final cleared = [for (final i in inLines) ?_clear(i)];
    events.add(LinesCleared(lines: lines, cells: cleared));
    return [for (final id in hitIds.toList()..sort()) _gemsBeforeClear[id]!];
  }

  /// Every gem on the board after fusion, by id (step 7 needs the positions
  /// of gems whose cells a clear already removed).
  Map<int, Gem> _gemsBeforeClear = const {};

  /// Clears cell [i] once per turn by the step-6 rules; returns the change,
  /// or null when the cell was empty or already cleared this turn.
  ClearedCell? _clear(int i) {
    if (_cleared.contains(i)) return null;
    final before = cells[i];
    final after = GameEngine.clearResult(before);
    if (after == null) return null;
    _cleared.add(i);
    cells[i] = after;
    return ClearedCell(row: i ~/ _n, col: i % _n, before: before, after: after);
  }

  // §2.4 step 7 — Any gem with at least one cell in a cleared line bursts:
  // clear its 2 rows and 2 columns completely (same clear rules as step 6).
  // Gems hit by a burst also burst (BFS); the chain depth d starts at 1 for
  // the first wave. Every gem bursts at most once per turn. Within a wave,
  // gems burst in ascending id order (D016).
  //
  // Returns the chain depth of each burst, in burst order.
  List<int> burst(List<Gem> firstWave) {
    final depths = <int>[];
    final burst = <int>{};
    var wave = firstWave;
    var depth = 1;
    while (wave.isNotEmpty) {
      final waveIds = {for (final gem in wave) gem.id};
      final hit = <int>{};
      for (final gem in wave) {
        burst.add(gem.id);
        final changed = <ClearedCell>[];
        for (final i in _burstArea(gem)) {
          final id = cells[i].gemId;
          if (id != null && !burst.contains(id) && !waveIds.contains(id)) {
            hit.add(id);
          }
          final change = _clear(i);
          if (change != null) {
            changed.add(change);
            if (change.removed) cellsClearedByBursts++;
          }
        }
        events.add(
          GemBurst(
            gemId: gem.id,
            depth: depth,
            row: gem.row,
            col: gem.col,
            color: gem.color,
            cells: changed,
          ),
        );
        depths.add(depth);
      }
      wave = [for (final id in hit.toList()..sort()) _gemsBeforeClear[id]!];
      depth++;
    }
    return depths;
  }

  /// Cells that Gem Bursts turned `empty` this turn (a stone that only
  /// cracked is not removed). Scored at +5 each (§2.5, D020).
  int cellsClearedByBursts = 0;

  /// Flat indices of [gem]'s 2 rows and 2 columns, each once, row-major.
  static List<int> _burstArea(Gem gem) {
    final area = <int>{};
    for (var r = 0; r < _n; r++) {
      for (var c = 0; c < _n; c++) {
        final inRows = r == gem.row || r == gem.row + 1;
        final inCols = c == gem.col || c == gem.col + 1;
        if (inRows || inCols) area.add(_i(r, c));
      }
    }
    return area.toList();
  }
}
