import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

import '../../debug/scene_harness.dart';
import '../chromatile_game.dart';
import 'board_renderer.dart';

/// The board in the Flame game (BUILD_PLAN §6.2, P3.1): draws
/// `game.state.board` with the shared [BoardRenderer] (atlas blocks, gems
/// as single crystals, ice, stone) and holds no game logic. In S14's debug
/// tap mode a tap on a cell asks the game to place the picked piece there.
class BoardComponent extends PositionComponent
    with HasGameReference<ChromatileGame>, TapCallbacks, GameLayoutListener {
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
    _renderer?.paint(
      canvas,
      game.state.board,
      time: SceneClock.now(_elapsed),
      dpr: game.dpr,
      glyphs: game.glyphs,
    );
  }

  @override
  void onTapDown(TapDownEvent event) {
    final cell = _renderer?.layout.cellAt(event.localPosition.toOffset());
    if (cell != null) game.debugTapCell(cell.$1, cell.$2);
  }

  @override
  void onRemove() {
    _renderer?.dispose();
    _renderer = null;
    super.onRemove();
  }
}
