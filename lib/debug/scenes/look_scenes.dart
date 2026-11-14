import 'package:flutter/widgets.dart';

import '../../core/model/chroma_color.dart';
import '../../core/model/piece.dart';
import '../../core/model/piece_shape.dart';
import '../../game/board/board_layout.dart';
import '../../game/board/board_view.dart';
import '../../game/tray/workbench.dart';
import '../../theme/tokens.dart';
import '../../ui/hud/score_display.dart';
import '../../ui/kit/chroma_icon.dart';
import '../../ui/kit/coin_counter.dart';
import '../../ui/kit/sky_background.dart';
import 'board_scenes.dart';

/// Scene `look_midgame` (S13): the whole §6.2 game screen as a still — the
/// HUD (pause, the score with its §3.8 treatment, best with the crown,
/// coins), the mid-game board and the walnut workbench tray with two
/// pieces and the Prism Piece. It is the screen a store thumbnail shows,
/// so the competitor grid judges this composition (cool sky above, warm
/// wood below: §3.1 signature element 3).
class LookMidgameScene extends StatelessWidget {
  const LookMidgameScene({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final layout = BoardLayout.forScreen(size.width);
    return SkyBackground(
      child: Column(
        children: [
          // The HUD stays clear of the status bar (§6.2: safe-area aware);
          // the bench below may run under the navigation bar.
          SafeArea(
            bottom: false,
            child: SizedBox(
              height: size.height * Tokens.hudHeight + 12,
              child: const Padding(
                padding: EdgeInsets.fromLTRB(16, 18, 16, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ChromaIcon(ChromaIconKind.pause, size: 26),
                    Expanded(
                      child: Center(
                        child: ScoreDisplay(score: 4860, best: 12480),
                      ),
                    ),
                    CoinCounter(coins: 1240, size: 18),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: BoardView(board: midgameBoard, layout: layout),
            ),
          ),
          Workbench(
            cell: layout.cell,
            pieces: const [
              Piece(PieceShape.l4C, ChromaColor.ember),
              Piece(PieceShape.o2, ChromaColor.tide),
              Piece.prism(),
            ],
          ),
        ],
      ),
    );
  }
}
