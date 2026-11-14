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
/// from the left). In S14's debug tap mode a tap picks a slot.
class TrayComponent extends PositionComponent
    with HasGameReference<ChromatileGame>, TapCallbacks, GameLayoutListener {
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
      selected: game.selectedSlot?.index,
      bottomInset: l.trayInset,
    );
  }

  @override
  void onTapDown(TapDownEvent event) {
    final slot = WorkbenchRenderer.slotAt(event.localPosition.x, size.x);
    game.debugTapSlot(TraySlot.values[slot]);
  }

  @override
  void onRemove() {
    _renderer.dispose();
    super.onRemove();
  }
}
