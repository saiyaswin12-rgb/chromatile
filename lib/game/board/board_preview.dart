import 'package:flutter/foundation.dart';

import '../../core/engine/game_engine.dart';
import '../../core/engine/game_event.dart';
import '../../core/engine/game_state.dart';
import '../../core/model/chroma_color.dart';
import '../../core/model/tray.dart';

/// What the placement preview shows for a move (BUILD_PLAN §3.6): the ghost
/// cells, the lines the move would complete (with their purity and
/// dominant color) and the 2×2 areas that would fuse into a Gem. Built from
/// the engine's own `preview`, so the look never re-derives the rules.
@immutable
final class BoardPreview {
  const BoardPreview({
    required this.cells,
    required this.color,
    this.lines = const [],
    this.gemHints = const [],
  });

  /// The preview of playing [slot] at ([row], [col]) in [state], or null
  /// when the move is not legal.
  static BoardPreview? forMove(
    GameState state,
    TraySlot slot,
    int row,
    int col, {
    GameEngine? engine,
  }) {
    final (_, result) = (engine ?? GameEngine()).preview(state, slot, row, col);
    if (!result.accepted) return null;
    final placed = result.eventsOf<Placed>().single;
    return BoardPreview(
      cells: placed.cells,
      color: placed.color,
      lines: [for (final e in result.eventsOf<LinesCleared>()) ...e.lines],
      gemHints: [for (final f in result.eventsOf<Fused>()) (f.row, f.col)],
    );
  }

  /// The ghost cells.
  final List<(int, int)> cells;

  /// The color the piece would have on the board (a Prism Piece's row
  /// color).
  final ChromaColor color;

  /// Lines the move would complete.
  final List<ClearedLine> lines;

  /// Top-left cells of the 2×2 areas that would fuse into a Gem.
  final List<(int, int)> gemHints;
}
