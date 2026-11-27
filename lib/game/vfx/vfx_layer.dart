import 'dart:ui';

import 'package:flame/components.dart';

import '../../debug/scene_harness.dart';
import '../chromatile_game.dart';

/// Draws, in screen coordinates above the board and the tray and below the
/// dragged piece: the game-over falling blocks, the pooled particles
/// (shards, sparks, confetti), the light effects that must read over them
/// (spectral and burst beams, Pristine, the Prism Meter sparks, the
/// arriving Prism Piece) and the floating texts (score, PRISM ×4, NEW
/// BEST, PRISTINE).
class VfxLayer extends Component with HasGameReference<ChromatileGame> {
  VfxLayer() : super(priority: 50);

  Duration _elapsed = Duration.zero;

  @override
  void update(double dt) {
    _elapsed += Duration(microseconds: (dt * 1e6).round());
  }

  @override
  void render(Canvas canvas) {
    final l = game.layout;
    if (l != null) {
      game.gameOver.paintFalling(canvas, l, game.dpr, glyphs: game.glyphs);
    }
    game.particles.paint(canvas);
    game.player.paintOverParticles(canvas, time: SceneClock.now(_elapsed));
    game.player.paintTexts(canvas);
  }
}
