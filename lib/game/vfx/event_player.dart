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
import 'gem_renderer.dart';
import 'hitstop.dart';
import 'particles.dart';
import 'ripple.dart';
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

  /// The freeze-frame clock (§4.3): while it runs, the timelines stand
  /// still and the particles keep flying.
  final Hitstop hitstop = Hitstop();

  final List<_Playing> _active = [];

  /// Timelines still running.
  int get active => _active.length;

  /// Starts [timeline] now.
  void play(EventTimeline timeline) => _active.add(_Playing(timeline));

  /// Stops everything (restart).
  void clear() {
    _active.clear();
    particles.clear();
    hitstop.reset();
  }

  /// §8.4: drops wait during a hitstop and while a clear animation of
  /// 200 ms or more runs.
  bool get isLocked =>
      hitstop.active || _active.any((p) => p.t < p.timeline.lockUntil);

  /// Advances by [dt] seconds of real time and returns the game time that
  /// passed (less than [dt] while a hitstop freezes it). Every timeline
  /// stops exactly at a hitstop's start, fires it, and resumes when the
  /// freeze is over; the particles always run on real time.
  double update(double dt) {
    var left = (dt * 1e6).round();
    var game = 0;
    while (left > 0) {
      left = hitstop.consume(left);
      if (left <= 0) break;
      if (_triggerHitstops()) continue;
      // Run up to the next hitstop's start, or to the end of the frame.
      var step = left;
      for (final p in _active) {
        final next = p.nextHitstop;
        if (next != null) {
          step = math.min(step, (next.start - p.t).inMicroseconds);
        }
      }
      final d = Duration(microseconds: step);
      for (final p in _active) {
        final from = p.t;
        p.t += d;
        _fire(p, from, p.t);
      }
      game += step;
      left -= step;
    }
    _triggerHitstops();
    _active.removeWhere((p) => p.t > p.timeline.end);
    particles.update(dt);
    return game / 1e6;
  }

  // Starts the freeze of every hitstop cue a timeline stands on.
  bool _triggerHitstops() {
    var any = false;
    for (final p in _active) {
      for (
        var h = p.nextHitstop;
        h != null && h.start <= p.t;
        h = p.nextHitstop
      ) {
        hitstop.trigger(h.length);
        p.hitstopsFired++;
        any = true;
      }
    }
    return any;
  }

  // Effects whose start lies in [from, to) happen now (a cue at a
  // hitstop's start fires after the freeze).
  void _fire(_Playing p, Duration from, Duration to) {
    bool due(Duration start) => start >= from && start < to;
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
      particles.burstCell(
        board + rect.center,
        cell,
        shard,
        glow,
        palette: c.rainbow ? rainbow : null,
      );
    }
    for (final f in p.timeline.fusions) {
      if (!due(f.popStart)) continue;
      final rect = l.boardLayout.gemRectAt(f.row, f.col);
      particles.fusionSparks(
        board + rect.center,
        cell,
        Tokens.swatch(f.color).glow,
      );
    }
    for (final b in p.timeline.bursts) {
      if (!due(b.start)) continue;
      final rect = l.boardLayout.gemRectAt(b.row, b.col);
      particles.fusionSparks(
        board + rect.center,
        cell * 1.25,
        Tokens.swatch(b.color).glow,
        count: 12,
      );
    }
    for (final b in p.timeline.newBest) {
      if (due(b.start)) particles.confetti(newBestCenter(l), cell);
    }
  }

  /// The 5 chroma glows in spectrum (enum) order: the Prism Clear's
  /// rainbow shards and spectral bands.
  static final List<Color> rainbow = [
    for (final c in ChromaColor.values) Tokens.swatch(c).glow,
  ];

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
      // "PRISM ×4" sits just above the score text and rises with it.
      for (final cue in p.timeline.prismTexts) {
        final rect = l.boardLayout.cellRect(cue.row, cue.col);
        FloatText.paintPrism(
          canvas,
          cue,
          l.board.topLeft +
              rect.center -
              Offset(0, l.cell * 0.4 + FloatText.prismGap),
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

  /// The crystal scale of gem [gemId] while it forms (§4.3 Gem Fusion):
  /// 0 (hidden: its blocks are still sliding in) until the slide ends,
  /// then 0.8 → 1.08 → 1.0 over `Motion.fusionPop`; null when the gem is
  /// not forming.
  double? gemScale(int gemId) {
    for (final p in _active) {
      for (final f in p.timeline.fusions) {
        if (f.gemId != gemId || f.cleared) continue;
        final u = _secs(p.t - f.popStart) / _secs(Motion.fusionPop);
        if (u >= 1) return null;
        return p.t < f.popStart ? 0 : fusionScaleAt(u);
      }
    }
    return null;
  }

  /// The highest value `Motion.fusionPopCurve` reaches (its overshoot).
  static final double _popPeak = () {
    var peak = 1.0;
    for (var i = 0; i <= 4000; i++) {
      peak = math.max(peak, Motion.fusionPopCurve.transform(i / 4000));
    }
    return peak;
  }();

  /// The Gem Fusion pop at progress [u] (0–1): from 0.8, `elasticOut` to
  /// 1.0, with the curve's overshoot mapped so the peak is exactly 1.08
  /// (`Motion.fusionScaleKeys`).
  static double fusionScaleAt(double u) {
    const k = Motion.fusionScaleKeys;
    if (u <= 0) return k[0];
    if (u >= 1) return k[2];
    final e = Motion.fusionPopCurve.transform(u);
    if (e <= 1) return k[0] + (k[2] - k[0]) * e;
    return k[2] + (k[1] - k[2]) * (e - 1) / (_popPeak - 1);
  }

  /// The sky's Prism Clear tint now (§3.7): the color and how far toward
  /// it (0–1), rising over the first 12% of `Motion.skyPrismTint` and
  /// easing back to 0 by its end; (null, 0) when none runs.
  (ChromaColor?, double) get skyTint {
    ChromaColor? color;
    var strength = 0.0;
    final total = _secs(Motion.skyPrismTint);
    for (final p in _active) {
      for (final s in p.timeline.skyTints) {
        final u = _secs(p.t - s.start) / total;
        if (u < 0 || u >= 1) continue;
        const rise = 0.12;
        final k = u < rise
            ? Curves.easeOut.transform(u / rise)
            : 1 - Curves.easeInOut.transform((u - rise) / (1 - rise));
        if (k > strength) {
          strength = k;
          color = s.color;
        }
      }
    }
    return (color, strength);
  }

  /// The Gem Burst distortion now (§4.3), for the post-process: each
  /// burst's ripple, its radius growing to `Motion.burstRippleRadiusBoards`
  /// board widths (`easeOutCubic`) over `Motion.burstRipple`; and the
  /// chromatic aberration of the latest burst, `Motion.burstAberration` px
  /// decaying linearly over `Motion.burstAberrationDecay`. Null when
  /// nothing distorts. A burst still in its freeze-frame shows nothing yet.
  Distortion? get distortion {
    final l = layout();
    if (l == null || _active.isEmpty) return null;
    final ripples = <Ripple>[];
    var aberration = 0.0;
    var aberrationCenter = Offset.zero;
    var latest = -1.0;
    final ripple = _secs(Motion.burstRipple);
    final decay = _secs(Motion.burstAberrationDecay);
    final maxRadius = Motion.burstRippleRadiusBoards * l.board.width;
    for (final p in _active) {
      for (final b in p.timeline.bursts) {
        final u = _secs(p.t - b.start);
        if (u <= 0 || u >= ripple) continue;
        final center =
            l.board.topLeft + l.boardLayout.gemRectAt(b.row, b.col).center;
        final time = u / ripple;
        if (ripples.length < RippleEffect.slots) {
          ripples.add((
            center: center,
            radius: maxRadius * Curves.easeOutCubic.transform(time),
            time: time,
          ));
        }
        if (u < decay && (latest < 0 || u < latest)) {
          latest = u;
          aberration = Motion.burstAberration * (1 - u / decay);
          aberrationCenter = center;
        }
      }
    }
    if (ripples.isEmpty && aberration <= 0) return null;
    return (
      ripples: ripples,
      aberrationCenter: aberrationCenter,
      aberration: aberration,
    );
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
    Duration time = Duration.zero,
  }) {
    if (_active.isEmpty) return;
    final cells = <AtlasCell>[];
    final flashes = <(Rect, ChromaColor, double)>[];
    final flash = _secs(Motion.clearFlash);
    final fade = _secs(Motion.clearFade);
    for (final p in _active) {
      for (final c in p.timeline.clears) {
        final color = c.color;
        // Ice and stone: shards only; a bursting gem's cells: its crystal.
        if (color == null || c.gemId != null) continue;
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
      // §4.3 Gem Fusion: the 4 blocks slide 6% of a cell toward the 2×2
      // center (accelerating into the snap) before the crystal forms.
      for (final f in p.timeline.fusions) {
        if (p.t < f.start || p.t >= f.popStart) continue;
        final u = _secs(p.t - f.start) / _secs(Motion.fusionSlide);
        final d =
            Motion.fusionSlideFraction *
            board.cell *
            Curves.easeInCubic.transform(u.clamp(0.0, 1.0));
        for (final (i, (r, c)) in f.cells.indexed) {
          final toward = Offset(i.isEven ? d : -d, i < 2 ? d : -d);
          cells.add(
            AtlasCell(
              board.cellRect(r, c).shift(toward),
              f.color,
              f.variants[i],
            ),
          );
        }
      }
    }
    if (cells.isNotEmpty) {
      SkinAtlasCache.instance
          .get(const CandyGlass(), (board.cell * dpr).round(), glyphs: glyphs)
          .draw(canvas, cells);
    }
    for (final p in _active) {
      for (final b in p.timeline.bursts) {
        _paintBurstingGem(canvas, board, b, p.t, time);
      }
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
        // Prism lines: [paintOverParticles].
        if (b.line.isPrism) continue;
        LineBeam.paint(canvas, board, b, _secs(p.t - b.start));
      }
      for (final f in p.timeline.fusions) {
        _paintFusionLight(canvas, board, f, _secs(p.t - f.popStart));
      }
    }
  }

  /// Paints the Prism Clear's spectral beams (screen coordinates) above
  /// the particles, so the 5 chroma bands read over the shards and sparks
  /// of the shattering line instead of drowning in their glow (D050).
  void paintOverParticles(Canvas canvas) {
    final l = layout();
    if (l == null || _active.isEmpty) return;
    var translated = false;
    void translate() {
      if (translated) return;
      translated = true;
      final o = l.board.topLeft + shake;
      canvas
        ..save()
        ..translate(o.dx, o.dy);
    }

    for (final p in _active) {
      for (final b in p.timeline.beams) {
        if (!b.line.isPrism) continue;
        translate();
        LineBeam.paint(canvas, l.boardLayout, b, _secs(p.t - b.start));
      }
      // §4.3 Gem Burst: the 4 beams, above the shards like the spectral
      // beam (D050).
      for (final b in p.timeline.bursts) {
        final u = _secs(p.t - b.start);
        if (u <= 0 || u >= _secs(Motion.burstBeams)) continue;
        translate();
        BurstBeam.paint(canvas, l.boardLayout, b, u);
      }
    }
    if (translated) canvas.restore();
  }

  // A bursting gem (§4.3): its crystal from [BurstCue.shownFrom] (popping
  // in first when the same move fused it) until it bursts; then it swells
  // to `Motion.burstPopScale` and fades out over `Motion.burstPop` under a
  // white flash, while its cells leave as shards (D051).
  static void _paintBurstingGem(
    Canvas canvas,
    BoardLayout board,
    BurstCue b,
    Duration t,
    Duration time,
  ) {
    if (t < b.shownFrom) return;
    final rect = board.gemRectAt(b.row, b.col);
    final renderer = GemRenderer.instance;
    Rect scaled(double k) => Rect.fromCenter(
      center: rect.center,
      width: rect.width * k,
      height: rect.height * k,
    );
    if (t <= b.start) {
      final forms = b.formsAt;
      final k = forms == null
          ? 1.0
          : fusionScaleAt(_secs(t - forms) / _secs(Motion.fusionPop));
      renderer?.paint(canvas, scaled(k), b.color, time: time, gemId: b.gemId);
      return;
    }
    final v = _secs(t - b.start) / _secs(Motion.burstPop);
    if (v >= 1) return;
    final grow =
        1 + (Motion.burstPopScale - 1) * Curves.easeOutCubic.transform(v);
    final fade = 1 - Curves.easeInCubic.transform(v);
    final big = scaled(grow);
    canvas.saveLayer(
      big.inflate(rect.width),
      Paint()..color = Tokens.textHigh.withValues(alpha: fade),
    );
    renderer?.paint(canvas, big, b.color, time: time, gemId: b.gemId);
    canvas
      ..drawPath(
        GemRenderer.outline(big),
        Paint()
          ..color = Tokens.textHigh.withValues(
            alpha: 0.6 * (1 - Curves.easeOut.transform(v)),
          ),
      )
      ..restore();
  }

  // The Gem Fusion's white flash over the new crystal and its `glow` ring
  // shockwave, [u] seconds after the slide ended (D050).
  static void _paintFusionLight(
    Canvas canvas,
    BoardLayout board,
    FusionCue f,
    double u,
  ) {
    if (u < 0) return;
    final rect = board.gemRectAt(f.row, f.col);
    final glow = Tokens.swatch(f.color).glow;
    final flash = _secs(Motion.fusionFlash);
    if (u < flash) {
      final k = math.pow(1 - u / flash, 2).toDouble();
      final scale = f.cleared
          ? 1.0
          : fusionScaleAt(u / _secs(Motion.fusionPop));
      final shape = GemRenderer.outline(
        Rect.fromCenter(
          center: rect.center,
          width: rect.width * scale,
          height: rect.height * scale,
        ),
      );
      canvas
        ..drawCircle(
          rect.center,
          rect.width * 0.9,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = Gradient.radial(
              rect.center,
              rect.width * 0.9,
              [
                Tokens.textHigh.withValues(alpha: 0.55 * k),
                glow.withValues(alpha: 0.25 * k),
                glow.withValues(alpha: 0),
              ],
              const [0, 0.45, 1],
            ),
        )
        ..drawPath(
          shape,
          Paint()..color = Tokens.textHigh.withValues(alpha: 0.9 * k),
        );
    }
    final ringT = u / _secs(Motion.fusionRing);
    if (ringT >= 1) return;
    final e = Curves.easeOutCubic.transform(ringT);
    final radius = rect.width * (0.5 + 0.95 * e);
    final fade = 1 - Curves.easeIn.transform(ringT);
    final width = board.cell * (0.22 - 0.17 * e);
    canvas
      ..drawCircle(
        rect.center,
        radius,
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 2.2
          ..color = glow.withValues(alpha: 0.45 * fade)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, board.cell * 0.12),
      )
      ..drawCircle(
        rect.center,
        radius,
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 0.6
          ..color = Color.lerp(
            glow,
            Tokens.textHigh,
            0.5,
          )!.withValues(alpha: 0.9 * fade),
      );
  }
}

final class _Playing {
  _Playing(this.timeline);
  final EventTimeline timeline;
  Duration t = Duration.zero;
  int hitstopsFired = 0;

  /// The next hitstop cue this timeline hasn't fired yet.
  HitstopCue? get nextHitstop => hitstopsFired < timeline.hitstops.length
      ? timeline.hitstops[hitstopsFired]
      : null;
}
