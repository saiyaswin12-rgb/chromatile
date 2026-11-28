import 'dart:ui';

import 'package:flame/components.dart';

import '../../debug/scene_harness.dart';
import '../chromatile_game.dart';
import '../game_over_sequence.dart';
import 'board_renderer.dart';

/// The board in the Flame game (BUILD_PLAN §6.2, P3.1): draws
/// `game.state.board` with the shared [BoardRenderer] (atlas blocks, gems
/// as single crystals, ice, stone) and the drag's snap preview, and holds
/// no game logic. While a dropped piece is landing it shows the board from
/// before the move (`game.displayBoard`).
class BoardComponent extends PositionComponent
    with HasGameReference<ChromatileGame>, GameLayoutListener {
  BoardComponent();

  BoardRenderer? _renderer;
  Duration _elapsed = Duration.zero;

  @override
  void onMount() {
    super.onMount();
    onLayout();
  }

  @override
  void onLayout() {
    final l = game.layout;
    if (l == null) return;
    position = Vector2(l.board.left, l.board.top);
    size = Vector2(l.board.width, l.board.height);
    if (_renderer?.layout != l.boardLayout) {
      _renderer?.dispose();
      _renderer = BoardRenderer(l.boardLayout);
    }
  }

  @override
  void update(double dt) {
    _elapsed += Duration(microseconds: (dt * 1e6).round());
  }

  @override
  void render(Canvas canvas) {
    final renderer = _renderer;
    if (renderer == null) return;
    final player = game.player;
    final shake = player.shake;
    if (shake != Offset.zero) {
      canvas
        ..save()
        ..translate(shake.dx, shake.dy);
    }
    // §4.6: the board greys out, then its blocks fall away (drawn by the
    // VfxLayer once they leave).
    final over = game.gameOver;
    final grey = over.active && over.saturation < 1;
    if (grey) {
      canvas.saveLayer(
        renderer.layout.bounds.inflate(BoardRenderer.haloMargin),
        Paint()
          ..colorFilter = GameOverSequence.saturationFilter(
            over.saturation,
            brightness: over.dim,
          ),
      );
    }
    final look = game.streak.look;
    renderer.paint(
      canvas,
      over.remaining(game.displayBoard),
      rimIntensity: look.rim,
      rimFire: look.fire,
      rimHeat: look.heat,
      danger: game.dangerLevel,
      time: SceneClock.now(_elapsed),
      dpr: game.dpr,
      preview: game.drag.preview,
      previewOpacity: game.drag.previewOpacity,
      glyphs: game.glyphs,
      cellScale: player.active == 0 ? null : player.squashScale,
      gemScale: player.active == 0 ? null : player.gemScale,
      overBlocks: (c) => player.paintBoardEffects(
        c,
        renderer.layout,
        game.dpr,
        glyphs: game.glyphs,
        time: SceneClock.now(_elapsed),
        current: game.displayBoard,
      ),
    );
    if (grey) canvas.restore();
    if (shake != Offset.zero) canvas.restore();
  }

  @override
  void onRemove() {
    _renderer?.dispose();
    _renderer = null;
    super.onRemove();
  }
}
