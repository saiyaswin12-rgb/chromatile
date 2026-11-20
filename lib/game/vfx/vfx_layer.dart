import 'dart:ui';

import 'package:flame/components.dart';

import '../chromatile_game.dart';

/// Draws, in screen coordinates above the board and the tray and below the
/// dragged piece: the game-over falling blocks, the pooled particles
/// (shards, sparks, confetti), the Prism Clear's spectral beams and the
/// floating texts (score, PRISM ×4, NEW BEST).
class VfxLayer extends Component with HasGameReference<ChromatileGame> {
  VfxLayer() : super(priority: 50);

  @override
  void render(Canvas canvas) {
    final l = game.layout;
    if (l != null) {
      game.gameOver.paintFalling(canvas, l, game.dpr, glyphs: game.glyphs);
    }
    game.particles.paint(canvas);
    game.player.paintOverParticles(canvas);
    game.player.paintTexts(canvas);
  }
}
