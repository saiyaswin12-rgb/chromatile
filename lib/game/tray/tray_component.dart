import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

import '../../core/model/tray.dart';
import '../../debug/scene_harness.dart';
import '../chromatile_game.dart';
import 'workbench.dart';

/// The tray in the Flame game (BUILD_PLAN §6.2, P3.1): the 3 slots of
/// `game.state.tray`, pieces at 0.62 scale, resting on the workbench ledge
/// ([WorkbenchRenderer]: `benchWood` plank, grain, brass strip, lamp light
/// from the left). A pointer down on a slot picks its piece up; the drag
/// itself is `game.drag` (S15).
class TrayComponent extends PositionComponent
    with HasGameReference<ChromatileGame>, DragCallbacks, GameLayoutListener {
  TrayComponent();

  final WorkbenchRenderer _renderer = WorkbenchRenderer();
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
    position = Vector2(l.tray.left, l.tray.top);
    size = Vector2(l.tray.width, l.tray.height);
  }

  @override
  void update(double dt) {
    _elapsed += Duration(microseconds: (dt * 1e6).round());
  }

  @override
  void render(Canvas canvas) {
    final l = game.layout;
    if (l == null) return;
    _renderer.paint(
      canvas,
      Size(size.x, size.y),
      pieces: game.state.tray.slots,
      cell: l.trayCell,
      dpr: game.dpr,
      time: SceneClock.now(_elapsed),
      hidden: game.drag.hiddenSlot?.index,
      slotScale: game.player.dealScale,
      bottomInset: l.trayInset,
    );
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    final slot = WorkbenchRenderer.slotAt(event.localPosition.x, size.x);
    game.drag.start(
      event.pointerId,
      TraySlot.values[slot],
      event.canvasPosition.toOffset(),
    );
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    // Flame 1.38 builds the update from Flutter's `globalPosition`, which
    // is already the new pointer position, and then adds `delta` again for
    // its "end" position: the "start" position is the true pointer (D045).
    game.drag.move(event.pointerId, event.canvasStartPosition.toOffset());
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    game.drag.end(event.pointerId);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    // Cancel first: super turns the cancel into an end, which is then a
    // no-op instead of a drop.
    game.drag.cancelPointer(event.pointerId);
    super.onDragCancel(event);
  }

  @override
  void onRemove() {
    _renderer.dispose();
    super.onRemove();
  }
}
