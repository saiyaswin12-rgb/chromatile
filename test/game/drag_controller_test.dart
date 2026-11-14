import 'dart:ui';

import 'package:chromatile/core/engine/game_engine.dart';
import 'package:chromatile/core/model/piece.dart';
import 'package:chromatile/core/model/tray.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/drag_controller.dart';
import 'package:chromatile/game/game_layout.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:chromatile/theme/tokens.dart';
import 'package:flutter_test/flutter_test.dart';

/// A game laid out on a [screen] (not mounted: the controller is pure
/// logic over the game's state, layout and `place`).
ChromatileGame laidOut({int seed = 4, Size screen = const Size(360, 800)}) =>
    ChromatileGame(seed: seed)
      ..applyLayout(GameScreenLayout.compute(screen), 3);

/// Runs [seconds] of frames at 60 fps.
void run(DragController d, double seconds) {
  for (var t = 0.0; t < seconds - 1e-9; t += 1 / 60) {
    d.update(1 / 60);
  }
}

/// The first tray slot holding a piece, and that piece.
(TraySlot, Piece) firstPiece(ChromatileGame g) {
  final slot = g.state.tray.occupiedSlots.first;
  return (slot, g.state.tray[slot]!);
}

/// ([row], [col]) moved in so [piece] fits on the board.
(int, int) fit(Piece piece, int row, int col) =>
    (row.clamp(0, 8 - piece.shape.height), col.clamp(0, 8 - piece.shape.width));

Offset trayTouch(ChromatileGame g, TraySlot slot) {
  final t = g.layout!.tray;
  return Offset(t.left + t.width / 6 * (2 * slot.index + 1), t.center.dy);
}

void main() {
  test('pickup: 0.62 → 1.0 in 90 ms with the shadow growing', () {
    final g = laidOut();
    final d = g.drag;
    var pickups = 0;
    d.onPickup = () => pickups++;
    final (slot, piece) = firstPiece(g);
    expect(d.start(1, slot, trayTouch(g, slot)), isTrue);
    expect(pickups, 1);
    expect(d.phase, DragPhase.dragging);
    expect(d.hiddenSlot, slot);
    expect(d.visual!.piece, piece);
    expect(d.visual!.scale, Tokens.trayPieceScale);
    expect(d.visual!.shadow, Motion.liftShadowFrom);
    d.update(0.045);
    final mid = d.visual!.scale;
    expect(mid, greaterThan(0.62));
    expect(mid, lessThan(1));
    d.update(0.05);
    expect(d.visual!.scale, closeTo(1, 1e-9));
    expect(d.visual!.shadow, closeTo(Motion.liftShadowTo, 1e-9));
  });

  test('the spring follows without overshoot (critically damped)', () {
    final g = laidOut();
    final d = g.drag;
    final (slot, piece) = firstPiece(g);
    d.start(1, slot, trayTouch(g, slot));
    final touch = d.touchForAnchor(piece.shape, 2, 2);
    d.move(1, touch);
    final start = d.visual!.center;
    // Where the center must end: the anchor's center.
    final pitch = g.layout!.boardLayout.pitch;
    final w =
        piece.shape.width * g.layout!.cell +
        (piece.shape.width - 1) * Tokens.cellGap;
    final h =
        piece.shape.height * g.layout!.cell +
        (piece.shape.height - 1) * Tokens.cellGap;
    final goal =
        g.layout!.board.topLeft +
        g.layout!.boardLayout.origin +
        Offset(2 * pitch + w / 2, 2 * pitch + h / 2);
    final total = goal - start;
    var previous = 0.0;
    for (var i = 0; i < 60; i++) {
      d.update(1 / 60);
      // Progress along the start→goal line never passes 1 and never goes
      // backwards.
      final p =
          ((d.visual!.center - start).dx * total.dx +
              (d.visual!.center - start).dy * total.dy) /
          (total.distanceSquared);
      expect(p, lessThanOrEqualTo(1 + 1e-6));
      expect(p, greaterThanOrEqualTo(previous - 1e-9));
      previous = p;
    }
    expect((d.visual!.center - goal).distance, lessThan(0.5));
    // Not 1:1: one frame after a jump the piece is still on its way.
    d.move(1, touch + const Offset(60, 0));
    d.update(1 / 60);
    expect((d.visual!.center - goal).dx, inExclusiveRange(1, 59));
  });

  test('snap: the ghost appears on a valid anchor and lerps in over 60 ms', () {
    final g = laidOut();
    final d = g.drag;
    final (slot, piece) = firstPiece(g);
    d.start(1, slot, trayTouch(g, slot));
    final (r, c) = fit(piece, 3, 1);
    d.move(1, d.touchForAnchor(piece.shape, r, c));
    // Frame by frame until the anchor appears.
    var frames = 0;
    while (d.anchor == null && frames < 120) {
      d.update(1 / 120);
      frames++;
    }
    expect(d.anchor, isNotNull);
    expect(d.previewOpacity, lessThan(1));
    run(d, 0.07);
    expect(d.previewOpacity, 1);
    // On its way the piece may pass over other valid anchors; once the
    // spring settles the ghost is on the target.
    run(d, 1);
    expect(d.anchor, (r, c));
    expect(d.previewOpacity, 1);
    expect(d.preview!.cells, GameEngine.footprint(piece.shape, r, c));
    // Nothing is committed by previewing.
    expect(g.state.turn, 0);
  });

  test('hysteresis keeps the ghost between two anchors', () {
    final g = laidOut();
    final d = g.drag;
    final (slot, piece) = firstPiece(g);
    final pitch = g.layout!.boardLayout.pitch;
    d.start(1, slot, trayTouch(g, slot));
    final at = d.touchForAnchor(piece.shape, 2, 2);
    d.move(1, at);
    run(d, 1);
    expect(d.anchor, (2, 2));
    // 0.55 cell toward (2, 3): nearer (2, 3), but within the hysteresis.
    d.move(1, at + Offset(0.55 * pitch, 0));
    run(d, 1);
    expect(d.anchor, (2, 2));
    // 0.7 cell: past it, so (2, 3) takes over.
    d.move(1, at + Offset(0.7 * pitch, 0));
    run(d, 1);
    expect(d.anchor, (2, 3));
    // And back at 0.45: (2, 3) holds (hysteresis works both ways).
    d.move(1, at + Offset(0.45 * pitch, 0));
    run(d, 1);
    expect(d.anchor, (2, 3));
  });

  test('a valid drop commits through the engine, then lands in 120 ms', () {
    final g = laidOut();
    final d = g.drag;
    final placed = <bool>[];
    d.onPlaced = (r) => placed.add(r.accepted);
    final (slot, piece) = firstPiece(g);
    final before = g.state;
    d.start(1, slot, trayTouch(g, slot));
    final (r, c) = fit(piece, 4, 4);
    d.move(1, d.touchForAnchor(piece.shape, r, c));
    run(d, 0.5);
    d.end(1);
    final (expected, _) = GameEngine().place(before, slot, r, c);
    expect(g.state, expected);
    expect(placed, [true]);
    expect(d.phase, DragPhase.landing);
    expect(g.displayBoard, before.board, reason: 'old board while landing');
    expect(d.hiddenSlot, isNull);
    run(d, Motion.drop.inMicroseconds / 1e6 + 1 / 60);
    expect(d.phase, DragPhase.idle);
    expect(d.visual, isNull);
    expect(g.displayBoard, g.state.board);
  });

  test('an invalid drop returns along an arc and changes nothing', () {
    final g = laidOut();
    final d = g.drag;
    var invalid = 0;
    d.onInvalidDrop = () => invalid++;
    final (slot, _) = firstPiece(g);
    final before = g.state;
    d.start(1, slot, trayTouch(g, slot));
    final home = d.visual!.center; // the piece's resting center
    d.move(1, const Offset(20, 40)); // over the HUD: no anchor
    run(d, 0.5);
    expect(d.anchor, isNull);
    d.end(1);
    expect(g.state, same(before));
    expect(invalid, 1);
    expect(d.phase, DragPhase.returning);
    expect(d.hiddenSlot, slot);
    // Mid-flight the arc lifts the piece above the straight line.
    final from = d.visual!.center;
    run(d, 0.06);
    final mid = d.visual!.center;
    final lineY =
        from.dy +
        (mid.dx - from.dx) * (home.dy - from.dy) / (home.dx - from.dx);
    expect(mid.dy, lessThan(lineY - 5));
    expect(d.visual!.scale, lessThan(1));
    run(d, Motion.invalidReturn.inMicroseconds / 1e6);
    expect(d.phase, DragPhase.idle);
    expect(d.hiddenSlot, isNull);
  });

  test('a drop off-screen returns the piece', () {
    final g = laidOut();
    final d = g.drag;
    final (slot, _) = firstPiece(g);
    final before = g.state;
    d.start(1, slot, trayTouch(g, slot));
    d.move(1, const Offset(-400, -900));
    run(d, 0.3);
    d.end(1);
    expect(g.state, same(before));
    expect(d.phase, DragPhase.returning);
  });

  test('multi-touch: extra pointers are ignored', () {
    final g = laidOut();
    final d = g.drag;
    final slots = g.state.tray.occupiedSlots;
    final (slot, piece) = firstPiece(g);
    d.start(1, slot, trayTouch(g, slot));
    expect(d.start(2, slots.last, trayTouch(g, slots.last)), isFalse);
    d.move(1, d.touchForAnchor(piece.shape, 0, 0));
    d.move(2, const Offset(0, 0));
    run(d, 0.5);
    expect(d.anchor, (0, 0));
    d.end(2);
    expect(d.phase, DragPhase.dragging);
    d.end(1);
    expect(g.state.turn, 1);
  });

  test('cancel (app paused mid-drag) returns the piece without a sound', () {
    final g = laidOut();
    final d = g.drag;
    var invalid = 0;
    d.onInvalidDrop = () => invalid++;
    final (slot, piece) = firstPiece(g);
    final before = g.state;
    d.start(1, slot, trayTouch(g, slot));
    d.move(1, d.touchForAnchor(piece.shape, 1, 1));
    run(d, 0.3);
    d.cancel();
    expect(d.phase, DragPhase.returning);
    expect(invalid, 0);
    d.end(1); // the pointer lifting later does nothing
    expect(g.state, same(before));
    d.cancelPointer(1);
    run(d, 0.3);
    expect(d.phase, DragPhase.idle);
  });

  test('restart puts a dragged piece back at once', () {
    final g = laidOut();
    final (slot, _) = firstPiece(g);
    g.drag.start(1, slot, trayTouch(g, slot));
    g.restart();
    expect(g.drag.phase, DragPhase.idle);
    expect(g.state.turn, 0);
  });

  test('no drag from an empty slot or after game over', () {
    final over = laidOut();
    final ended = ChromatileGame(
      seed: 1,
      initial: over.state.copyWith(isOver: true),
    )..applyLayout(over.layout!, 3);
    final (s0, _) = firstPiece(ended);
    expect(ended.drag.start(1, s0, trayTouch(ended, s0)), isFalse);

    final g = laidOut();
    final d = g.drag;
    final (slot, piece) = firstPiece(g);
    d.start(1, slot, trayTouch(g, slot));
    d.move(1, d.touchForAnchor(piece.shape, 0, 0));
    run(d, 0.5);
    d.end(1);
    run(d, 0.2);
    expect(g.state.tray[slot], isNull);
    expect(d.start(1, slot, trayTouch(g, slot)), isFalse);
  });

  test('a small screen (320 × 480) still drags and drops', () {
    final g = laidOut(screen: const Size(320, 480));
    final d = g.drag;
    final (slot, piece) = firstPiece(g);
    d.start(1, slot, trayTouch(g, slot));
    final (r, c) = fit(piece, 5, 2);
    d.move(1, d.touchForAnchor(piece.shape, r, c));
    run(d, 0.5);
    expect(d.anchor, (r, c));
    d.end(1);
    expect(g.state.turn, 1);
  });
}
