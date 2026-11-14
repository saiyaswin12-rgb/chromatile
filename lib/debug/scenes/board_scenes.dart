import 'package:flutter/widgets.dart';

import '../../core/engine/game_state.dart';
import '../../core/model/board_state.dart';
import '../../core/model/chroma_color.dart';
import '../../core/model/piece.dart';
import '../../core/model/piece_shape.dart';
import '../../core/model/tray.dart';
import '../../game/board/board_layout.dart';
import '../../game/board/board_preview.dart';
import '../../game/board/board_view.dart';
import '../../ui/kit/sky_background.dart';

/// The board placed as on the game screen: centred horizontally, a little
/// above the middle (the HUD is above, the tray below; §6.2).
Widget _onSky(BuildContext context, Widget Function(BoardLayout) board) {
  final width = MediaQuery.sizeOf(context).width;
  final layout = BoardLayout.forScreen(width);
  return SkyBackground(
    child: Align(alignment: const Alignment(0, -0.28), child: board(layout)),
  );
}

/// Scene `board_empty`: the slab, rim, halo and the 64 empty wells.
class BoardEmptyScene extends StatelessWidget {
  const BoardEmptyScene({super.key});

  @override
  Widget build(BuildContext context) => _onSky(
    context,
    (layout) => BoardView(board: BoardState.empty(), layout: layout),
  );
}

/// The mid-game board: every color, 2 gems, 3 ice, 2 stone, 1 cracked.
final BoardState midgameBoard = BoardState.fromAscii('''
  .RR...SI
  .RaaA..I
  ..aaA.TT
  V..A.OTT
  VV..tt..
  VVTTtts.
  ..O..I.R
  S.OAARR.
''');

/// Scene `board_midgame` (S11).
class BoardMidgameScene extends StatelessWidget {
  const BoardMidgameScene({super.key});

  @override
  Widget build(BuildContext context) => _onSky(
    context,
    (layout) => BoardView(board: midgameBoard, layout: layout),
  );
}

/// Scene `drag_preview_static`: an amber domino hovering at (7, 4)–(7, 5).
/// It would complete row 7 as 7 amber + 1 orchid (purity 7, the near-miss
/// tint) and, with the amber blocks at (6, 3), (6, 4) and (7, 3), fuse a
/// Gem at (6, 3) (the 2×2 hint). The static look only; dragging is S15.
/// The preview comes from the engine, so it shows what the rules do.
class DragPreviewStaticScene extends StatelessWidget {
  const DragPreviewStaticScene({super.key});

  /// The board with row 7 one move from complete.
  static final BoardState board = BoardState.fromAscii('''
    .RR...SI
    .RaaA..I
    ..aaA.TT
    V..A.OTT
    VV..tt..
    VVTTtts.
    ..OAA.IR
    AAAA..AO
  ''');

  static GameState get state => GameState.start(
    board: board,
    tray: Tray([
      const Piece(PieceShape.dominoH, ChromaColor.amber),
      null,
      null,
    ]),
    seed: 1,
  );

  static BoardPreview? get preview =>
      BoardPreview.forMove(state, TraySlot.left, 7, 4);

  @override
  Widget build(BuildContext context) => _onSky(
    context,
    (layout) => BoardView(board: board, layout: layout, preview: preview),
  );
}
