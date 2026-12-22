import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart' show Curve;

import '../core/engine/game_engine.dart';
import '../core/engine/resolution_result.dart';
import '../core/model/board_state.dart';
import '../core/model/piece.dart';
import '../core/model/piece_shape.dart';
import '../core/model/tray.dart';
import '../theme/motion.dart';
import '../theme/tokens.dart';
import 'board/board_preview.dart';
import 'chromatile_game.dart';
import 'tray/workbench.dart';

/// What the drag layer draws: [piece] centered at [center] (screen
/// coordinates) at [scale] of the board size, lifted with a shadow offset
/// of [shadow] × the cell size.
final class DraggedPiece {
  const DraggedPiece({
    required this.piece,
    required this.slot,
    required this.center,
    required this.scale,
    required this.shadow,
  });

  final Piece piece;
  final TraySlot slot;
  final Offset center;
  final double scale;
  final double shadow;
}

enum DragPhase { idle, dragging, landing, returning }

/// Drag and drop of tray pieces (BUILD_PLAN §4.1, §3.6, P3.2): pickup
/// (0.62 → 1.0 in 90 ms, shadow 0.06·s → 0.18·s), the piece drawn above
/// the finger, a critically damped spring follow, snapping to the nearest
/// valid anchor within 0.5 cell (with hysteresis), the engine-driven
/// preview, the drop (commit through the engine, then a 120 ms
/// `easeOutBack` landing) and the invalid drop (back to the slot along an
/// arc, 220 ms `easeOutQuart`).
///
/// Pure logic over [ChromatileGame] (its state, layout and `place`):
/// pointer calls come from `TrayComponent`, time from [update], and the
/// drawing reads [visual], [preview], [previewOpacity], [hiddenSlot] and
/// [boardOverride].
final class DragController {
  DragController(this.game);

  final ChromatileGame game;

  /// Hooks for the pickup haptic and sound and the `invalid` sound (the
  /// `place` sound is part of the move's timeline).
  void Function()? onPickup;
  void Function(ResolutionResult result)? onPlaced;
  void Function()? onInvalidDrop;

  /// While true, a release waits on its anchor until drops unlock (§8.4:
  /// input locks during clear animations of 200 ms or more; pickup and
  /// dragging stay free).
  bool Function()? isDropLocked;
  bool _releasePending = false;

  /// Extra distance (cells) the current anchor keeps the ghost before a
  /// nearer anchor takes over, so it doesn't flicker between two (D045).
  static const double hysteresisCells = 0.15;

  /// The longest physics step; longer frames are split (stable spring).
  static const double maxStep = 1 / 240;

  DragPhase _phase = DragPhase.idle;
  int? _pointer;
  TraySlot? _slot;
  Piece? _piece;
  Offset _touch = Offset.zero;
  Offset _center = Offset.zero;
  Offset _velocity = Offset.zero;
  double _scale = Motion.pickupScaleFrom;
  double _pickupSeconds = 0;

  (int, int)? _anchor;
  BoardPreview? _preview;
  double _ghost = 0;

  // Landing / returning animation.
  Offset _animFrom = Offset.zero;
  Offset _animTo = Offset.zero;
  double _animScaleFrom = 1;
  double _animScaleTo = 1;
  double _animSeconds = 0;
  Duration _animDuration = Duration.zero;
  Curve _animCurve = Motion.dropCurve;
  BoardState? _boardBefore;

  DragPhase get phase => _phase;

  /// The tray slot whose piece is off the bench (dragged or flying back).
  TraySlot? get hiddenSlot =>
      _phase == DragPhase.dragging || _phase == DragPhase.returning
      ? _slot
      : null;

  /// The board to draw while the dropped piece is still landing: the board
  /// before the move (the engine has already committed it).
  BoardState? get boardOverride =>
      _phase == DragPhase.landing ? _boardBefore : null;

  /// The anchor the ghost is on (the piece's top-left cell), if any.
  (int, int)? get anchor => _anchor;

  /// The snap preview (ghost, lines, Gem hints) and its fade-in.
  BoardPreview? get preview => _ghost > 0 ? _preview : null;
  double get previewOpacity => _ghost;

  /// The piece to draw above everything, or null.
  DraggedPiece? get visual {
    final piece = _piece;
    final slot = _slot;
    if (_phase == DragPhase.idle || piece == null || slot == null) return null;
    final lift = _phase == DragPhase.dragging
        ? Motion.pickupCurve.transform(_pickupProgress)
        : _phase == DragPhase.returning
        ? 1 - _animProgress
        : 0.0;
    return DraggedPiece(
      piece: piece,
      slot: slot,
      center: _center,
      scale: _scale,
      shadow:
          Motion.liftShadowFrom +
          (Motion.liftShadowTo - Motion.liftShadowFrom) * lift,
    );
  }

  double get _pickupProgress =>
      (_pickupSeconds / _secs(Motion.pickup)).clamp(0.0, 1.0);

  double get _animProgress =>
      (_animSeconds / _secs(_animDuration)).clamp(0.0, 1.0);

  static double _secs(Duration d) => d.inMicroseconds / 1e6;

  // ── Geometry ────────────────────────────────────────────────────────────

  double get _cell => game.layout!.cell;

  /// A [shape]'s size at board scale.
  Size _size(PieceShape shape) => Size(
    shape.width * _cell + (shape.width - 1) * Tokens.cellGap,
    shape.height * _cell + (shape.height - 1) * Tokens.cellGap,
  );

  /// The center of [shape] resting in tray [slot].
  Offset _trayCenter(TraySlot slot, PieceShape shape) {
    final l = game.layout!;
    final origin = WorkbenchRenderer.pieceOrigin(
      slot.index,
      shape,
      l.tray.size,
      l.trayCell,
      bottomInset: l.trayInset,
    );
    final s = _size(shape) * Tokens.trayPieceScale;
    return l.tray.topLeft + origin + Offset(s.width / 2, s.height / 2);
  }

  /// Where the piece's center goes for a touch at [touch]: horizontally on
  /// the finger, with its bottom row's center `fingerOffsetCells` cells
  /// above it, so the finger never covers the piece (D045).
  Offset _targetFor(Offset touch, PieceShape shape) {
    final size = _size(shape);
    final bottomRowCenter = touch.dy - Motion.fingerOffsetCells * _cell;
    return Offset(touch.dx, bottomRowCenter - size.height / 2 + _cell / 2);
  }

  /// The touch point that puts a dragged [shape]'s top-left cell exactly
  /// on ([row], [col]) once the spring settles: the inverse of the finger
  /// offset (tests and the S18 play-test drive real gestures with it).
  Offset touchForAnchor(PieceShape shape, int row, int col) {
    final size = _size(shape);
    final center =
        _anchorTopLeft(row, col) + Offset(size.width / 2, size.height / 2);
    return Offset(
      center.dx,
      center.dy +
          size.height / 2 -
          _cell / 2 +
          Motion.fingerOffsetCells * _cell,
    );
  }

  /// Board cell (0, 0)'s top-left on screen.
  Offset get _boardOrigin =>
      game.layout!.board.topLeft + game.layout!.boardLayout.origin;

  /// The screen top-left of a piece whose top-left cell is ([row], [col]).
  Offset _anchorTopLeft(int row, int col) {
    final pitch = game.layout!.boardLayout.pitch;
    return _boardOrigin + Offset(col * pitch, row * pitch);
  }

  // ── Pointer input ───────────────────────────────────────────────────────

  /// A pointer went down on tray [slot] at [touch]. Returns whether a
  /// drag started (false: empty slot, game over, no layout, or another
  /// pointer is already dragging, so extra fingers are ignored).
  bool start(int pointer, TraySlot slot, Offset touch) {
    if (_phase == DragPhase.dragging) return false;
    final piece = game.state.tray[slot];
    if (piece == null || game.state.isOver || game.layout == null) {
      return false;
    }
    _finishAnimation();
    _phase = DragPhase.dragging;
    _pointer = pointer;
    _slot = slot;
    _piece = piece;
    _touch = touch;
    _center = _trayCenter(slot, piece.shape);
    _velocity = Offset.zero;
    _scale = Motion.pickupScaleFrom;
    _pickupSeconds = 0;
    _anchor = null;
    _preview = null;
    _ghost = 0;
    _releasePending = false;
    onPickup?.call();
    return true;
  }

  /// The dragging pointer moved to [touch].
  void move(int pointer, Offset touch) {
    if (_phase != DragPhase.dragging || pointer != _pointer) return;
    if (_releasePending) return; // the finger is already up
    _touch = touch;
  }

  /// The dragging pointer lifted: drop on the ghost's anchor, or return.
  void end(int pointer) {
    if (_phase != DragPhase.dragging || pointer != _pointer) return;
    if (_ghost > 0 && _anchor != null && (isDropLocked?.call() ?? false)) {
      _releasePending = true;
      return;
    }
    _releasePending = false;
    final anchor = _ghost > 0 ? _anchor : null;
    if (anchor == null) return _return(invalid: true);
    final before = game.state.board;
    final result = game.place(_slot!, anchor.$1, anchor.$2);
    if (!result.accepted) return _return(invalid: true);
    onPlaced?.call(result);
    final size = _size(_piece!.shape);
    _boardBefore = before;
    _animate(
      DragPhase.landing,
      to:
          _anchorTopLeft(anchor.$1, anchor.$2) +
          Offset(size.width / 2, size.height / 2),
      scaleTo: 1,
      duration: Motion.drop,
      curve: Motion.dropCurve,
    );
    _clearSnap();
  }

  /// The dragging pointer was cancelled by the system.
  void cancelPointer(int pointer) {
    if (pointer == _pointer) cancel();
  }

  /// Cancels a drag (app paused, pointer lost): the piece goes back to its
  /// slot. With [instant] it is there at once (restart).
  void cancel({bool instant = false}) {
    _releasePending = false;
    if (_phase == DragPhase.dragging) _return(invalid: false);
    if (instant) _finishAnimation();
  }

  void _return({required bool invalid}) {
    _animate(
      DragPhase.returning,
      to: _trayCenter(_slot!, _piece!.shape),
      scaleTo: Motion.pickupScaleFrom,
      duration: Motion.invalidReturn,
      curve: Motion.invalidReturnCurve,
    );
    _clearSnap();
    if (invalid) onInvalidDrop?.call();
  }

  void _animate(
    DragPhase phase, {
    required Offset to,
    required double scaleTo,
    required Duration duration,
    required Curve curve,
  }) {
    _phase = phase;
    _pointer = null;
    _animFrom = _center;
    _animTo = to;
    _animScaleFrom = _scale;
    _animScaleTo = scaleTo;
    _animSeconds = 0;
    _animDuration = duration;
    _animCurve = curve;
  }

  void _clearSnap() {
    _anchor = null;
    _preview = null;
    _ghost = 0;
  }

  void _finishAnimation() {
    if (_phase == DragPhase.landing || _phase == DragPhase.returning) {
      _toIdle();
    }
  }

  void _toIdle() {
    _phase = DragPhase.idle;
    _pointer = null;
    _slot = null;
    _piece = null;
    _boardBefore = null;
    _clearSnap();
  }

  // ── Time ────────────────────────────────────────────────────────────────

  /// Advances the drag by [dt] seconds.
  void update(double dt) {
    switch (_phase) {
      case DragPhase.idle:
        return;
      case DragPhase.dragging:
        _updateDrag(dt);
      case DragPhase.landing:
      case DragPhase.returning:
        _updateAnimation(dt);
    }
  }

  void _updateDrag(double dt) {
    // A restart or another change emptied the slot under us.
    if (game.state.tray[_slot!] != _piece || game.layout == null) {
      return _toIdle();
    }
    _pickupSeconds += dt;
    _scale =
        Motion.pickupScaleFrom +
        (Motion.pickupScaleTo - Motion.pickupScaleFrom) *
            Motion.pickupCurve.transform(_pickupProgress);
    final target = _targetFor(_touch, _piece!.shape);
    var left = dt;
    while (left > 0) {
      final h = math.min(left, maxStep);
      final accel =
          (target - _center) * Motion.dragSpringStiffness -
          _velocity * Motion.dragSpringDamping;
      _velocity += accel * h;
      _center += _velocity * h;
      left -= h;
    }
    _updateSnap(dt);
    if (_releasePending && !(isDropLocked?.call() ?? false)) end(_pointer!);
  }

  void _updateSnap(double dt) {
    final shape = _piece!.shape;
    final size = _size(shape);
    final topLeft = _center - Offset(size.width / 2, size.height / 2);
    final pitch = game.layout!.boardLayout.pitch;
    final rel = (topLeft - _boardOrigin) / pitch;
    final board = game.state.board;
    double dist((int, int) a) =>
        math.sqrt(math.pow(rel.dy - a.$1, 2) + math.pow(rel.dx - a.$2, 2));

    (int, int)? best;
    var bestD = double.infinity;
    for (final r in {rel.dy.floor(), rel.dy.ceil()}) {
      for (final c in {rel.dx.floor(), rel.dx.ceil()}) {
        final d = dist((r, c));
        if (d <= Motion.snapDistanceCells &&
            d < bestD &&
            GameEngine.canPlace(board, shape, r, c)) {
          best = (r, c);
          bestD = d;
        }
      }
    }
    final current = _anchor;
    if (current != null &&
        dist(current) <= Motion.snapDistanceCells + hysteresisCells &&
        GameEngine.canPlace(board, shape, current.$1, current.$2) &&
        (best == null || bestD > dist(current) - hysteresisCells)) {
      best = current; // keep it
    }

    final lerp = dt / _secs(Motion.snapLerp);
    if (best == null) {
      _anchor = null;
      _ghost = math.max(0, _ghost - lerp);
      return;
    }
    if (best != current) {
      _anchor = best;
      _preview = BoardPreview.forMove(
        game.state,
        _slot!,
        best.$1,
        best.$2,
        engine: game.engine,
      );
    }
    _ghost = math.min(1, _ghost + lerp);
  }

  void _updateAnimation(double dt) {
    _animSeconds += dt;
    final p = _animProgress;
    final e = _animCurve.transform(p);
    final straight = Offset.lerp(_animFrom, _animTo, e)!;
    if (_phase == DragPhase.returning) {
      // An arc: bulge upward by a quarter of the distance at mid-flight.
      final lift = (_animTo - _animFrom).distance * 0.25 * 4 * e * (1 - e);
      _center = straight - Offset(0, lift);
    } else {
      _center = straight;
    }
    _scale = _animScaleFrom + (_animScaleTo - _animScaleFrom) * e;
    if (p >= 1) _toIdle();
  }
}
