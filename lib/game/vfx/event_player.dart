import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart' show Curves;

import '../../core/model/cell.dart';
import '../../core/model/chroma_color.dart';
import '../../services/haptics_service.dart';
import '../../theme/motion.dart';
import '../../theme/skins/block_skin.dart';
import '../../theme/skins/candy_glass.dart';
import '../../theme/skins/skin_atlas.dart';
import '../../theme/tokens.dart';
import '../board/board_layout.dart';
import '../game_layout.dart';
import 'beams.dart';
import 'event_timeline.dart';
import 'float_text.dart';
import 'particles.dart';
import 'shake.dart';

/// Plays [EventTimeline]s (BUILD_PLAN §8.4, P3.3): several can run at once
/// (the next piece may be placed while effects finish). It fires the
/// timed side effects (shards and sparks into the shared
/// [ParticleSystem], haptics) and answers what the renderers ask: a
/// placed cell's squash, the cells still leaving the board, the beams, the
/// shake, a tray piece's pop-in scale, and whether drops are locked.
final class EventPlayer {
  EventPlayer({
    required this.particles,
    required this.layout,
    HapticsService? haptics,
  }) : haptics = haptics ?? HapticsService();

  final ParticleSystem particles;

  /// The screen layout, for where cells are on screen.
  final GameScreenLayout? Function() layout;

  final HapticsService haptics;

  final List<_Playing> _active = [];

  /// Timelines still running.
  int get active => _active.length;

  /// Starts [timeline] now.
  void play(EventTimeline timeline) => _active.add(_Playing(timeline));

  /// Stops everything (restart).
  void clear() {
    _active.clear();
    particles.clear();
  }

  /// §8.4: drops wait while a clear animation of 200 ms or more runs.
  bool get isLocked => _active.any((p) => p.t < p.timeline.lockUntil);

  /// Advances every timeline by [dt] seconds, firing what starts.
  void update(double dt) {
    final step = Duration(microseconds: (dt * 1e6).round());
    for (final p in _active) {
      final from = p.t;
      p.t += step;
      _fire(p, from, p.t);
    }
    _active.removeWhere((p) => p.t > p.timeline.end);
    particles.update(dt);
  }

  // Effects whose start lies in (from, to] (or exactly 0 on the first
  // step) happen now.
  void _fire(_Playing p, Duration from, Duration to) {
    bool due(Duration start) =>
        start <= to &&
        (start > from || (from == Duration.zero && start == from));
    final l = layout();
    for (final h in p.timeline.haptics) {
      if (due(h.start)) haptics.play(h.kind);
    }
    if (l == null) return;
    final board = l.board.topLeft;
    final cell = l.cell;
    for (final c in p.timeline.clears) {
      if (!due(c.start)) continue;
      final rect = l.boardLayout.cellRect(c.cell.row, c.cell.col);
      final (shard, glow) = _colors(c);
      particles.burstCell(board + rect.center, cell, shard, glow);
    }
    for (final b in p.timeline.newBest) {
      if (due(b.start)) particles.confetti(newBestCenter(l), cell);
    }
  }

  /// Where "NEW BEST" and its confetti appear: centered just below the
  /// HUD score (screen coordinates).
  static Offset newBestCenter(GameScreenLayout l) =>
      Offset(l.hud.center.dx, l.hud.bottom + 18);

  /// Paints the floating score texts and "NEW BEST" (screen coordinates,
  /// above the particles).
  void paintTexts(Canvas canvas) {
    final l = layout();
    if (l == null || _active.isEmpty) return;
    for (final p in _active) {
      for (final cue in p.timeline.texts) {
        final rect = l.boardLayout.cellRect(cue.row, cue.col);
        FloatText.paintScore(
          canvas,
          cue,
          l.board.topLeft + rect.center - Offset(0, l.cell * 0.4),
          _secs(p.t - cue.start),
          screenWidth: l.screen.width,
        );
      }
      for (final b in p.timeline.newBest) {
        FloatText.paintNewBest(canvas, newBestCenter(l), _secs(p.t - b.start));
      }
    }
  }

  static (Color, Color) _colors(ClearCue c) {
    final color = c.color;
    if (color != null) {
      final sw = Tokens.swatch(color);
      return (sw.base, sw.glow);
    }
    return switch (c.cell.before.kind) {
      CellKind.ice => (Tokens.ice, Tokens.ice),
      _ => (Tokens.stoneLight, Tokens.textMid),
    };
  }

  static double _secs(Duration d) => d.inMicroseconds / 1e6;

  /// The placement squash of cell ([row], [col]) (1 when none).
  double squashScale(int row, int col) {
    var scale = 1.0;
    for (final p in _active) {
      for (final s in p.timeline.squashes) {
        if (s.row != row || s.col != col) continue;
        scale *= squashAt(_secs(p.t - s.start) / _secs(Motion.squash));
      }
    }
    return scale;
  }

  /// The squash curve at progress [x] (0–1): 1.0 → 0.88 → 1.06 → 1.0 over
  /// three equal eased segments (§4.1).
  static double squashAt(double x) {
    if (x <= 0 || x >= 1) return 1;
    const keys = Motion.squashKeys;
    final seg = x * (keys.length - 1);
    final i = seg.floor();
    final f = Curves.easeInOut.transform(seg - i);
    return keys[i] + (keys[i + 1] - keys[i]) * f;
  }

  /// A tray piece's pop-in (§4.1 tray deal) as a fraction of its resting
  /// tray size: 0 before its start, `elasticOut` to 1 over `dealPop`.
  double dealScale(int slot) {
    for (final p in _active.reversed) {
      for (final d in p.timeline.deals) {
        if (d.slot != slot) continue;
        final u = _secs(p.t - d.start) / _secs(Motion.dealPop);
        if (u >= 1) return 1;
        if (u <= 0) return 0;
        final s =
            Motion.dealScaleFrom +
            (Motion.dealScaleTo - Motion.dealScaleFrom) *
                Motion.dealCurve.transform(u);
        return s / Motion.dealScaleTo;
      }
    }
    return 1;
  }

  /// The current shake offset (summed over running shakes).
  Offset get shake {
    var o = Offset.zero;
    for (final p in _active) {
      for (final s in p.timeline.shakes) {
        o += ScreenShake.offset(s, _secs(p.t - s.start));
      }
    }
    return o;
  }

  /// Paints the cells still leaving the board and the line beams (board
  /// coordinates, above the blocks): before its start a cell sits intact;
  /// then a 40 ms flash to `light` + `textHigh` at 60%; then it scales to
  /// 1.18 and turns ±6° while fading out over 200 ms (`easeInCubic`).
  void paintBoardEffects(
    Canvas canvas,
    BoardLayout board,
    double dpr, {
    bool glyphs = false,
  }) {
    if (_active.isEmpty) return;
    final cells = <AtlasCell>[];
    final flashes = <(Rect, ChromaColor, double)>[];
    final flash = _secs(Motion.clearFlash);
    final fade = _secs(Motion.clearFade);
    for (final p in _active) {
      for (final c in p.timeline.clears) {
        final color = c.color;
        if (color == null) continue; // ice and stone: shards only
        final u = _secs(p.t - c.start);
        if (u >= flash + fade) continue;
        final rect = board.cellRect(c.cell.row, c.cell.col);
        final variant = BlockSkin.variantFor(
          c.cell.row,
          c.cell.col,
          c.cell.before.placementId ?? 0,
        );
        if (u < flash) {
          cells.add(AtlasCell(rect, color, variant));
          if (u >= 0) flashes.add((rect, color, 1));
          continue;
        }
        final v = ((u - flash) / fade).clamp(0.0, 1.0);
        final e = Motion.clearFadeCurve.transform(v);
        // ±6°, the sign and size fixed per cell.
        final spin =
            ((c.cell.row * 7 + c.cell.col * 13) % 11 / 10 * 2 - 1) *
            Motion.clearRotateDegrees *
            math.pi /
            180;
        cells.add(
          AtlasCell(
            rect,
            color,
            variant,
            scale: 1 + (Motion.clearScaleTo - 1) * Curves.easeOut.transform(v),
            rotation: spin * v,
            opacity: 1 - e,
          ),
        );
        if (v < 0.25) flashes.add((rect, color, 1 - v / 0.25));
      }
    }
    if (cells.isNotEmpty) {
      SkinAtlasCache.instance
          .get(const CandyGlass(), (board.cell * dpr).round(), glyphs: glyphs)
          .draw(canvas, cells);
    }
    // §4.5: the odd cell of a purity-7 line flashes `textHigh` first.
    final odd = _secs(Motion.oddCellFlash);
    for (final p in _active) {
      for (final o in p.timeline.oddCells) {
        final u = _secs(p.t - o.start) / odd;
        if (u < 0 || u >= 1) continue;
        final rect = board.cellRect(o.row, o.col);
        final k = math.sin(math.pi * u);
        canvas
          ..drawRRect(
            RRect.fromRectAndRadius(
              rect.inflate(board.cell * 0.08 * k),
              Radius.circular(Tokens.cellRadius * board.cell),
            ),
            Paint()
              ..color = Tokens.textHigh.withValues(alpha: 0.35 * k)
              ..maskFilter = MaskFilter.blur(
                BlurStyle.normal,
                board.cell * 0.18,
              ),
          )
          ..drawRRect(
            RRect.fromRectAndRadius(
              rect,
              Radius.circular(Tokens.cellRadius * board.cell),
            ),
            Paint()..color = Tokens.textHigh.withValues(alpha: 0.85 * k),
          );
      }
    }
    for (final (rect, color, k) in flashes) {
      final c = Color.lerp(Tokens.swatch(color).light, Tokens.textHigh, 0.5)!;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect,
          Radius.circular(Tokens.cellRadius * board.cell),
        ),
        Paint()..color = c.withValues(alpha: Motion.clearFlashAlpha * k),
      );
    }
    for (final p in _active) {
      for (final b in p.timeline.beams) {
        LineBeam.paint(canvas, board, b, _secs(p.t - b.start));
      }
    }
  }
}

final class _Playing {
  _Playing(this.timeline);
  final EventTimeline timeline;
  Duration t = Duration.zero;
}
