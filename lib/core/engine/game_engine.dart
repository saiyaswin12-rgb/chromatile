import '../config/game_config.dart';
import '../model/board_state.dart';
import '../model/cell.dart';
import '../model/chroma_color.dart';
import '../model/gem.dart';
import '../model/piece.dart';
import '../model/piece_shape.dart';
import '../model/tray.dart';
import 'game_event.dart';
import 'game_state.dart';
import 'resolution_result.dart';

/// The rules engine (BUILD_PLAN §2.4, §8.4): turns a [GameState] and a move
/// into the next state plus the ordered [ResolutionResult] event list.
///
/// Pure and deterministic: the same state and move always give the same
/// result. The VFX layer only plays the events back.
///
/// S04 implements resolution steps 1–7; S05 adds steps 3 and 8–12.
final class GameEngine {
  GameEngine({this.config = const GameConfig()});

  final GameConfig config;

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
  ) {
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
    if (piece.isPrism) {
      // §2.4 step 3 (Prism recolor, §2.6) is implemented in S05.
      throw UnimplementedError('Prism Piece placement arrives in S05');
    }

    final turn = _Turn(state.board, state.nextGemId);

    // §2.4 step 2 — Place: write the cells as `block` with the piece's
    // color and a new placementId (§2.1).
    turn.place(slot, piece, row, col, placementId: state.turn + 1);

    // §2.4 step 3 — Prism recolor: S05.

    // §2.4 step 4 — Gem Fusion.
    turn.fuse();

    // §2.4 step 5 — Line detection.
    final lines = turn.detectLines();

    // §2.4 step 6 — Clear.
    final gemsHit = turn.clearLines(lines);

    // §2.4 step 7 — Gem Burst.
    turn.burst(gemsHit);

    // §2.4 steps 8–12 (score, streak, meter, tray, game over): S05.

    final next = state.copyWith(
      board: BoardState.fromCells(turn.cells),
      turn: state.turn + 1,
      nextGemId: turn.nextGemId,
    );
    return (next, ResolutionResult(turn.events));
  }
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
    int col, {
    required int placementId,
  }) {
    final color = piece.color!;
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
  void burst(List<Gem> firstWave) {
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
          if (change != null) changed.add(change);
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
      }
      wave = [for (final id in hit.toList()..sort()) _gemsBeforeClear[id]!];
      depth++;
    }
  }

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
