import '../gen/rng.dart';
import '../model/board_state.dart';
import '../model/gem.dart';
import '../model/tray.dart';

/// The three play modes (BUILD_PLAN §2.9).
enum GameMode { classic, journey, daily }

/// The complete, immutable state of a run (BUILD_PLAN §8.4). `GameEngine`
/// turns one `GameState` into the next; saves (S31) and the determinism
/// check serialize it with [toJson].
final class GameState {
  GameState({
    required this.board,
    required this.tray,
    required List<int> rngState,
    this.score = 0,
    this.best = 0,
    this.streak = 0,
    this.miss = 0,
    this.meter = 0,
    this.prismPending = false,
    this.turn = 0,
    this.nextGemId = 1,
    this.mode = GameMode.classic,
    this.isOver = false,
  }) : rngState = List.unmodifiable(rngState) {
    if (rngState.length != 4) {
      throw ArgumentError.value(rngState, 'rngState', 'expected 4 values');
    }
  }

  /// The start of a run on [board] (empty for Classic, a preset for
  /// Journey) with [tray] already dealt and the generator seeded by [seed].
  /// [nextGemId] starts above every gem id already on the board.
  factory GameState.start({
    required Tray tray,
    required int seed,
    BoardState? board,
    int best = 0,
    GameMode mode = GameMode.classic,
  }) {
    final b = board ?? BoardState.empty();
    var nextGemId = 1;
    for (final cell in b.cells) {
      final id = cell.gemId;
      if (id != null && id >= nextGemId) nextGemId = id + 1;
    }
    return GameState(
      board: b,
      tray: tray,
      rngState: Rng(seed).state,
      best: best,
      nextGemId: nextGemId,
      mode: mode,
    );
  }

  factory GameState.fromJson(Map<String, Object?> json) => GameState(
    board: BoardState.fromJson(json['board']! as Map<String, Object?>),
    tray: Tray.fromJson(json['tray']! as Map<String, Object?>),
    rngState: (json['rng']! as List<Object?>).cast<int>(),
    score: json['score']! as int,
    best: json['best']! as int,
    streak: json['streak']! as int,
    miss: json['miss']! as int,
    meter: json['meter']! as int,
    prismPending: json['prismPending']! as bool,
    turn: json['turn']! as int,
    nextGemId: json['nextGemId']! as int,
    mode: GameMode.values.byName(json['mode']! as String),
    isOver: json['over']! as bool,
  );

  final BoardState board;
  final Tray tray;

  /// Run score so far (§2.5).
  final int score;

  /// Best score in this mode before or during the run.
  final int best;

  /// Current streak (§2.7).
  final int streak;

  /// Consecutive turns without a clear (§2.7).
  final int miss;

  /// Prism Meter charge (§2.4 step 10): 0–2 between turns, except that it
  /// can hold more while a Prism Piece is already pending (D019).
  final int meter;

  /// True when the next deal puts the Prism Piece in the right slot.
  final bool prismPending;

  /// Snapshot of the deal generator ([Rng.state]).
  final List<int> rngState;

  /// Placements made so far. The next placement's `placementId` is
  /// `turn + 1` (preset cells use 0, §2.1).
  final int turn;

  /// Id the next fused Gem gets.
  final int nextGemId;

  final GameMode mode;

  /// True once step 12 found no fitting piece.
  final bool isOver;

  /// The gems on the board by id. Derived from the board's cells, which are
  /// the single source of truth (D013).
  Map<int, Gem> get gems => {for (final gem in board.gems) gem.id: gem};

  /// A generator restored from [rngState].
  Rng get rng => Rng.fromState(rngState);

  GameState copyWith({
    BoardState? board,
    Tray? tray,
    int? score,
    int? best,
    int? streak,
    int? miss,
    int? meter,
    bool? prismPending,
    List<int>? rngState,
    int? turn,
    int? nextGemId,
    GameMode? mode,
    bool? isOver,
  }) => GameState(
    board: board ?? this.board,
    tray: tray ?? this.tray,
    score: score ?? this.score,
    best: best ?? this.best,
    streak: streak ?? this.streak,
    miss: miss ?? this.miss,
    meter: meter ?? this.meter,
    prismPending: prismPending ?? this.prismPending,
    rngState: rngState ?? this.rngState,
    turn: turn ?? this.turn,
    nextGemId: nextGemId ?? this.nextGemId,
    mode: mode ?? this.mode,
    isOver: isOver ?? this.isOver,
  );

  Map<String, Object?> toJson() => {
    'board': board.toJson(),
    'tray': tray.toJson(),
    'rng': rngState,
    'score': score,
    'best': best,
    'streak': streak,
    'miss': miss,
    'meter': meter,
    'prismPending': prismPending,
    'turn': turn,
    'nextGemId': nextGemId,
    'mode': mode.name,
    'over': isOver,
  };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! GameState) return false;
    for (var i = 0; i < 4; i++) {
      if (rngState[i] != other.rngState[i]) return false;
    }
    return other.board == board &&
        other.tray == tray &&
        other.score == score &&
        other.best == best &&
        other.streak == streak &&
        other.miss == miss &&
        other.meter == meter &&
        other.prismPending == prismPending &&
        other.turn == turn &&
        other.nextGemId == nextGemId &&
        other.mode == mode &&
        other.isOver == isOver;
  }

  @override
  int get hashCode => Object.hash(
    board,
    tray,
    score,
    best,
    streak,
    miss,
    meter,
    prismPending,
    Object.hashAll(rngState),
    turn,
    nextGemId,
    mode,
    isOver,
  );

  @override
  String toString() =>
      'GameState(turn $turn, score $score, streak $streak/$miss, '
      'meter $meter${prismPending ? '+prism' : ''}, ${mode.name}'
      '${isOver ? ', over' : ''})\n${board.toAscii()}\n$tray';
}
