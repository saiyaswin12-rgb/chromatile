import 'dart:ui';

import 'package:flame/components.dart';

import '../debug/scene_harness.dart';
import '../theme/skins/block_skin.dart';
import '../theme/skins/candy_glass.dart';
import '../theme/skins/skin_atlas.dart';
import '../theme/tokens.dart';
import 'chromatile_game.dart';
import 'vfx/prism_piece_renderer.dart';

/// Draws the piece the player is dragging (or that is landing / flying
/// back), above the board and the tray (BUILD_PLAN §4.1): the Candied
/// Glass cells at the drag scale over a lift shadow that grows with the
/// pickup (0.06·s → 0.18·s offset).
class DragLayer extends Component with HasGameReference<ChromatileGame> {
  DragLayer() : super(priority: 100);

  Duration _elapsed = Duration.zero;

  /// Lift shadow alpha and blur (× cell). Not spec values (D045).
  static const double shadowAlpha = 0.45;
  static const double shadowBlur = 0.16;

  @override
  void update(double dt) {
    _elapsed += Duration(microseconds: (dt * 1e6).round());
  }

  @override
  void render(Canvas canvas) {
    final v = game.drag.visual;
    final l = game.layout;
    if (v == null || l == null) return;
    final shape = v.piece.shape;
    final cell = l.cell * v.scale;
    final gap = Tokens.cellGap * v.scale;
    final w = shape.width * cell + (shape.width - 1) * gap;
    final h = shape.height * cell + (shape.height - 1) * gap;
    final origin = v.center - Offset(w / 2, h / 2);
    final rects = [
      for (final o in shape.cells)
        Rect.fromLTWH(
          origin.dx + o.col * (cell + gap),
          origin.dy + o.row * (cell + gap),
          cell,
          cell,
        ),
    ];

    // The lift shadow, falling down and away from the lamp.
    final shadow = Path();
    final drop = Offset(0, v.shadow * cell);
    for (final r in rects) {
      shadow.addRRect(
        RRect.fromRectAndRadius(
          r.shift(drop),
          Radius.circular(Tokens.cellRadius * cell),
        ),
      );
    }
    canvas.drawPath(
      shadow,
      Paint()
        ..color = Tokens.bgDeep.withValues(alpha: shadowAlpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadowBlur * cell),
    );

    if (v.piece.isPrism) {
      for (final r in rects) {
        PrismPieceRenderer.instance?.paint(
          canvas,
          r,
          time: SceneClock.now(_elapsed),
          key: ('drag', v.slot.index),
        );
      }
      return;
    }
    final atlas = SkinAtlasCache.instance.get(
      const CandyGlass(),
      (l.cell * game.dpr).round(),
    );
    atlas.draw(canvas, [
      for (final (i, o) in shape.cells.indexed)
        AtlasCell(
          rects[i],
          v.piece.color!,
          BlockSkin.variantFor(o.row, o.col, v.slot.index + 1),
        ),
    ]);
  }
}
