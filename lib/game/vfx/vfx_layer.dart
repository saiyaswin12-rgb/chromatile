import 'dart:ui';

import 'package:flame/components.dart';

import '../chromatile_game.dart';

/// Draws the pooled particles (shards and sparks) in screen coordinates,
/// above the board and the tray and below the dragged piece.
class VfxLayer extends Component with HasGameReference<ChromatileGame> {
  VfxLayer() : super(priority: 50);

  @override
  void render(Canvas canvas) => game.particles.paint(canvas);
}
