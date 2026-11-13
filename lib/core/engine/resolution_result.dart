import 'game_event.dart';

/// Why `GameEngine.place` rejected a move (§2.4 step 1). A rejected move
/// leaves the state unchanged and has no events.
enum PlacementRejection {
  /// The chosen tray slot holds no piece.
  emptySlot,

  /// At least one target cell lies outside the board.
  outOfBounds,

  /// At least one target cell is not `empty`.
  occupied,

  /// The run is already over.
  gameOver,
}

/// The outcome of one `GameEngine.place` call (BUILD_PLAN §2.4): the ordered
/// [events] plus a summary derived from them, so the summary can never
/// disagree with the event list.
final class ResolutionResult {
  /// An accepted move with its events in rule order.
  ResolutionResult(List<GameEvent> events)
    : events = List.unmodifiable(events),
      rejection = null;

  /// A rejected move: no events, the state is unchanged.
  const ResolutionResult.rejected(PlacementRejection this.rejection)
    : events = const [];

  /// Every event of the turn, in §2.4 order.
  final List<GameEvent> events;

  /// Null when the move was accepted.
  final PlacementRejection? rejection;

  bool get accepted => rejection == null;

  /// The events of type [T], in order.
  List<T> eventsOf<T extends GameEvent>() => events.whereType<T>().toList();

  // ── Summary ───────────────────────────────────────────────────────────────

  /// Number of cells the placed piece covered (step 2).
  int get cellsPlaced {
    final placed = eventsOf<Placed>();
    return placed.isEmpty ? 0 : placed.first.cells.length;
  }

  /// Gems made by Gem Fusion this turn (step 4).
  int get gemsFused => eventsOf<Fused>().length;

  /// The full lines cleared in step 6.
  List<ClearedLine> get lines => [
    for (final e in eventsOf<LinesCleared>()) ...e.lines,
  ];

  /// Number of lines `n` cleared in step 6.
  int get linesCleared => lines.length;

  /// Number of Prism lines (purity 8) cleared in step 6.
  int get prismLines => lines.where((l) => l.isPrism).length;

  /// Number of gems that burst (step 7).
  int get gemsBurst => eventsOf<GemBurst>().length;

  /// Deepest chain depth reached by a Gem Burst, 0 when none burst.
  int get maxChainDepth => eventsOf<GemBurst>().fold(
    0,
    (deepest, e) => e.depth > deepest ? e.depth : deepest,
  );

  /// Cells changed by Gem Bursts (step 7), over all bursts. A stone that
  /// only cracked counts here; the +5 score counts only removed cells
  /// (D020, see `ScoreBreakdown.burstCells`).
  int get cellsClearedByBursts =>
      eventsOf<GemBurst>().fold(0, (sum, e) => sum + e.cells.length);

  /// Points scored this turn (step 8), 0 when not scored.
  int get points => eventsOf<Scored>().fold(0, (sum, e) => sum + e.points);

  /// True when the turn ended the run (step 12).
  bool get isGameOver => eventsOf<GameOver>().isNotEmpty;

  Map<String, Object?> toJson() => {
    if (rejection != null) 'rejected': rejection!.name,
    'events': [for (final e in events) e.toJson()],
  };

  @override
  String toString() => accepted
      ? 'ResolutionResult(${events.map((e) => e.type).join(', ')})'
      : 'ResolutionResult(rejected: ${rejection!.name})';
}
