// ASCII-board helpers for GameEngine tests (S04 step 5).
//
// Boards use the `BoardState.toAscii` letters: `.` empty, `R/A/V/T/O`
// blocks, lower-case for gems (2×2 squares), `I` ice, `S` stone, `s`
// cracked stone. Whitespace is ignored, so rows can be indented.
import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

/// A board from [ascii]. Blocks get [placementId] (presets use 0, §2.1)
/// unless [placements] (same layout, one digit per cell; any other
/// character keeps the default) gives a cell its own placementId.
BoardState board(String ascii, {String? placements, int placementId = 0}) {
  final base = BoardState.fromAscii(ascii, placementId: placementId);
  if (placements == null) return base;
  final ids = placements.replaceAll(RegExp(r'\s'), '').split('');
  expect(ids, hasLength(GameConfig.cellCount), reason: 'placements grid');
  final updates = <(int, int), Cell>{};
  for (var i = 0; i < ids.length; i++) {
    final id = int.tryParse(ids[i]);
    if (id == null) continue;
    final r = i ~/ GameConfig.boardSize;
    final c = i % GameConfig.boardSize;
    final cell = base.cellAt(r, c);
    updates[(r, c)] = switch (cell.kind) {
      CellKind.block => Cell.block(cell.color!, placementId: id),
      CellKind.gem => Cell.gem(
        cell.color!,
        gemId: cell.gemId!,
        placementId: id,
      ),
      _ => throw ArgumentError('placementId on a ${cell.kind.name} at $r,$c'),
    };
  }
  return base.withCells(updates);
}

/// A Classic state on [ascii] (see [board]) with [left], [middle] and
/// [right] in the tray. With `turn: 0` the next placement gets placementId 1.
GameState stateOf(
  String ascii, {
  Piece? left,
  Piece? middle,
  Piece? right,
  String? placements,
  int turn = 0,
}) => GameState.start(
  board: board(ascii, placements: placements),
  tray: Tray([left, middle, right]),
  seed: 1,
).copyWith(turn: turn);

/// A non-Prism piece.
Piece piece(PieceShape shape, ChromaColor color) => Piece(shape, color);

/// Places the left tray piece at ([row], [col]) with a default engine.
(GameState, ResolutionResult) play(GameState state, int row, int col) =>
    GameEngine().place(state, TraySlot.left, row, col);

/// [ascii] with whitespace removed and split into 8 rows, for comparing with
/// `BoardState.toAscii()`.
String rows(String ascii) {
  final chars = ascii.replaceAll(RegExp(r'\s'), '');
  return [
    for (var r = 0; r < GameConfig.boardSize; r++)
      chars.substring(r * GameConfig.boardSize, (r + 1) * GameConfig.boardSize),
  ].join('\n');
}

/// Expects [state]'s board to read as [ascii].
void expectBoard(GameState state, String ascii) =>
    expect(state.board.toAscii(), rows(ascii));

/// The event types of [result], in order.
List<String> types(ResolutionResult result) => [
  for (final e in result.events) e.type,
];

const ChromaColor ember = ChromaColor.ember;
const ChromaColor amber = ChromaColor.amber;
const ChromaColor verdant = ChromaColor.verdant;
const ChromaColor tide = ChromaColor.tide;
const ChromaColor orchid = ChromaColor.orchid;

const String emptyBoard = '''
........
........
........
........
........
........
........
........''';
