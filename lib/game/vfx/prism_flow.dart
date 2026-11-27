import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import '../../core/model/chroma_color.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../board/board_layout.dart';
import '../game_layout.dart';
import '../tray/workbench.dart';
import 'event_timeline.dart';
import 'prism_piece_renderer.dart';

/// The painters of the Prism loop (BUILD_PLAN §4.3, S21): the meter
/// charge sparks and the discharge into the tray, the Prism Piece's
/// arrival, its recolor wave across the row, and the Pristine light. The
/// [EventPlayer] decides when; these decide how it looks. Numbers that are
/// not in the spec are D052.
abstract final class PrismFlow {
  static double _secs(Duration d) => d.inMicroseconds / 1e6;

  /// The 5 chroma glows in spectrum (enum) order.
  static final List<Color> spectrum = [
    for (final c in ChromaColor.values) Tokens.swatch(c).glow,
  ];

  /// A spectral color cycling with [phase] (1 = once through the 5).
  static Color spectral(double phase) {
    final x = (phase % 1) * spectrum.length;
    final i = x.floor();
    return Color.lerp(
      spectrum[i % spectrum.length],
      spectrum[(i + 1) % spectrum.length],
      x - i,
    )!;
  }

  // ── Positions ──────────────────────────────────────────────────────────

  /// The screen position of board cell coordinates ([r], [c]) (cell
  /// (r, c)'s center is (r, c); fractions lie between cells).
  static Offset boardPoint(GameScreenLayout l, (double, double) rc) {
    final b = l.boardLayout;
    return l.board.topLeft +
        b.origin +
        Offset(rc.$2 * b.pitch + b.cell / 2, rc.$1 * b.pitch + b.cell / 2);
  }

  /// The center of tray slot [slot] where a 1-cell piece rests (screen).
  static Offset slotCenter(GameScreenLayout l, int slot) =>
      l.tray.topLeft +
      WorkbenchRenderer.slotRect(
        slot,
        l.tray.size,
        bottomInset: l.trayInset,
      ).center;

  /// Where an arriving Prism Piece starts its descent: just above the
  /// brass strip over its slot (the discharge spark flies here).
  static Offset arrivalTop(GameScreenLayout l, int slot) =>
      Offset(slotCenter(l, slot).dx, l.tray.top - l.trayCell * 0.9);

  /// The spark's bezier from [a] to [b] at eased progress [u]: it rises
  /// (or falls) from its source first, swinging slightly outward, then
  /// curves into its target.
  static Offset flightAt(Offset a, Offset b, double u) {
    final control = Offset(
      a.dx + (a.dx - b.dx) * 0.25,
      b.dy + (a.dy - b.dy) * 0.4,
    );
    final v = 1 - u;
    return a * (v * v) + control * (2 * v * u) + b * (u * u);
  }

  // ── Sparks ─────────────────────────────────────────────────────────────

  /// A spark flying from [a] to [b] at progress [u] (0–1, linear time):
  /// a white core in a colored glow with a fading trail. [color] null:
  /// the glow and trail cycle through the spectrum. [scale] sizes it
  /// (multiples of [cell]).
  static void paintSpark(
    Canvas canvas,
    Offset a,
    Offset b,
    double u,
    double cell, {
    ChromaColor? color,
    double scale = 1,
  }) {
    if (u < 0 || u >= 1) return;
    Offset at(double x) =>
        flightAt(a, b, Curves.easeInOutCubic.transform(x.clamp(0.0, 1.0)));
    Color tint(double x) =>
        color == null ? spectral(x * 2.2) : Tokens.swatch(color).glow;
    final plus = Paint()..blendMode = BlendMode.plus;
    // The trail: older positions, smaller and fainter.
    const trail = 9;
    for (var k = trail; k >= 1; k--) {
      final x = u - k * 0.028;
      if (x < 0) continue;
      final p = at(x);
      final f = 1 - k / (trail + 1);
      final r = cell * 0.26 * scale * f;
      canvas.drawCircle(
        p,
        r,
        plus
          ..shader = ui.Gradient.radial(p, r, [
            tint(x).withValues(alpha: 0.55 * f),
            tint(x).withValues(alpha: 0),
          ]),
      );
    }
    final p = at(u);
    final glow = cell * 0.62 * scale;
    canvas
      ..drawCircle(
        p,
        glow,
        plus
          ..shader = ui.Gradient.radial(
            p,
            glow,
            [
              Tokens.textHigh.withValues(alpha: 0.95),
              tint(u).withValues(alpha: 0.55),
              tint(u).withValues(alpha: 0),
            ],
            const [0, 0.3, 1],
          ),
      )
      ..drawCircle(p, cell * 0.11 * scale, Paint()..color = Tokens.textHigh);
  }

  // ── Arrival ────────────────────────────────────────────────────────────

  /// The Prism Piece arriving in [slot] (§4.3), [t] seconds after its
  /// start: the slot opens with a light burst (`Motion.arrivalBurst`) and
  /// the crystal descends from [arrivalTop], turning once and growing to
  /// its tray size, over `Motion.prismArrival`. [time] drives the
  /// crystal's own shimmer.
  static void paintArrival(
    Canvas canvas,
    GameScreenLayout l,
    int slot,
    double t, {
    required Duration time,
  }) {
    final total = _secs(Motion.prismArrival);
    if (t < 0 || t >= total) return;
    final s = slotCenter(l, slot);
    final tc = l.trayCell;
    final area = WorkbenchRenderer.slotRect(
      slot,
      l.tray.size,
      bottomInset: l.trayInset,
    ).shift(l.tray.topLeft);
    final plus = Paint()..blendMode = BlendMode.plus;

    // The slot opens: a vertical slit of light widening across the slot,
    // and a round burst.
    final burst = t / _secs(Motion.arrivalBurst);
    if (burst < 1) {
      final e = Curves.easeOutCubic.transform(burst);
      final fade = 1 - Curves.easeIn.transform(burst);
      final slit = Rect.fromCenter(
        center: s,
        width: tc * (0.15 + 2.6 * e),
        height: area.height * (0.5 + 0.4 * e),
      );
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(slit, Radius.circular(slit.width / 2)),
          plus
            ..shader = ui.Gradient.linear(
              slit.centerLeft,
              slit.centerRight,
              [
                Tokens.lampWarm.withValues(alpha: 0),
                Tokens.textHigh.withValues(alpha: 0.75 * fade),
                Tokens.lampWarm.withValues(alpha: 0),
              ],
              const [0, 0.5, 1],
            ),
        )
        ..drawCircle(
          s,
          tc * (0.8 + 2.2 * e),
          plus
            ..shader = ui.Gradient.radial(
              s,
              tc * (0.8 + 2.2 * e),
              [
                Tokens.textHigh.withValues(alpha: 0.65 * fade),
                Tokens.lampWarm.withValues(alpha: 0.3 * fade),
                Tokens.lampWarm.withValues(alpha: 0),
              ],
              const [0, 0.4, 1],
            ),
        );
    }

    // The crystal descends, turning, into its slot.
    final u = t / total;
    final e = Curves.easeOutCubic.transform(u);
    final top = arrivalTop(l, slot);
    final p = Offset.lerp(top, s, e)!;
    final size = tc * (0.6 + 0.4 * e);
    final turn = (1 - e) * 2 * math.pi;
    canvas
      ..save()
      ..translate(p.dx, p.dy)
      ..rotate(turn);
    PrismPieceRenderer.instance?.paint(
      canvas,
      Rect.fromCenter(center: Offset.zero, width: size, height: size),
      time: time,
      key: ('arrival', slot),
    );
    canvas.restore();
    // A short white flash as it settles.
    if (u > 0.85) {
      final k = math.sin(math.pi * (u - 0.85) / 0.15);
      canvas.drawCircle(
        s,
        tc * 0.9,
        plus
          ..shader = ui.Gradient.radial(s, tc * 0.9, [
            Tokens.textHigh.withValues(alpha: 0.45 * k),
            Tokens.textHigh.withValues(alpha: 0),
          ]),
      );
    }
  }

  /// Where the arriving crystal is [t] seconds into its arrival (the dust
  /// trails from here).
  static Offset arrivalAt(GameScreenLayout l, int slot, double t) {
    final u = (t / _secs(Motion.prismArrival)).clamp(0.0, 1.0);
    return Offset.lerp(
      arrivalTop(l, slot),
      slotCenter(l, slot),
      Curves.easeOutCubic.transform(u),
    )!;
  }

  // ── Recolor wave ───────────────────────────────────────────────────────

  /// The light of the recolor wave [r] at timeline time [t] (board
  /// coordinates, over the blocks): a glint passing each cell of the row,
  /// and the Prism crystal melting into its block with a white flash.
  /// The blocks' hue shift itself is drawn by the player (atlas cells).
  static void paintRecolorLight(
    Canvas canvas,
    BoardLayout board,
    RecolorCue r,
    Duration t, {
    required Duration time,
  }) {
    if (t < r.start) return;
    final sw = Tokens.swatch(r.color);
    final shift = _secs(Motion.recolorShift);
    final plus = Paint()..blendMode = BlendMode.plus;
    for (var c = 0; c < 8; c++) {
      final v = _secs(t - r.startFor(c)) / shift;
      if (v < 0 || v >= 1) continue;
      final k = math.sin(math.pi * v);
      final rect = board.cellRect(r.row, c);
      canvas
        ..drawCircle(
          rect.center,
          board.cell * 0.95,
          plus
            ..shader = ui.Gradient.radial(rect.center, board.cell * 0.95, [
              sw.glow.withValues(alpha: 0.42 * k),
              sw.glow.withValues(alpha: 0),
            ]),
        )
        ..drawRRect(
          RRect.fromRectAndRadius(
            rect,
            Radius.circular(Tokens.cellRadius * board.cell),
          ),
          plus
            ..shader = null
            ..color = Color.lerp(
              sw.light,
              Tokens.textHigh,
              0.5,
            )!.withValues(alpha: 0.38 * k),
        );
    }

    // The crystal melts into its block.
    final m = _secs(t - r.start) / _secs(Motion.prismMorph);
    if (m >= 1) return;
    final rect = board.cellRect(r.row, r.col);
    final grow = 1 + 0.25 * Curves.easeOut.transform(m);
    final fade = 1 - Curves.easeIn.transform(m);
    canvas.saveLayer(
      rect.inflate(board.cell * 3),
      Paint()..color = Tokens.textHigh.withValues(alpha: fade),
    );
    PrismPieceRenderer.instance?.paint(
      canvas,
      Rect.fromCenter(
        center: rect.center,
        width: rect.width * grow,
        height: rect.height * grow,
      ),
      time: time,
      key: ('melt', r.row * 8 + r.col),
    );
    canvas.restore();
    final flash = math.pow(1 - m, 2).toDouble();
    canvas.drawCircle(
      rect.center,
      board.cell * 1.3,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = ui.Gradient.radial(
          rect.center,
          board.cell * 1.3,
          [
            Tokens.textHigh.withValues(alpha: 0.8 * flash),
            sw.glow.withValues(alpha: 0.35 * flash),
            sw.glow.withValues(alpha: 0),
          ],
          const [0, 0.35, 1],
        ),
    );
  }

  // ── Pristine ───────────────────────────────────────────────────────────

  /// The Pristine light [t] seconds in (board coordinates): the whole
  /// board flashes gold (`Motion.pristineFlash`) and a gold shockwave
  /// spreads slowly from its center over `Motion.pristine`.
  static void paintPristineLight(Canvas canvas, BoardLayout board, double t) {
    final total = _secs(Motion.pristine);
    if (t < 0 || t >= total) return;
    final bounds = board.bounds;
    final c = bounds.center;
    final plus = Paint()..blendMode = BlendMode.plus;
    final f = t / _secs(Motion.pristineFlash);
    if (f < 1) {
      const rise = 0.15;
      final k = f < rise
          ? Curves.easeOut.transform(f / rise)
          : 1 - Curves.easeIn.transform((f - rise) / (1 - rise));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          bounds,
          const Radius.circular(Tokens.boardRadius),
        ),
        plus
          ..shader = ui.Gradient.radial(
            c,
            bounds.width * 0.75,
            [
              Tokens.textHigh.withValues(alpha: 0.55 * k),
              Tokens.gold.withValues(alpha: 0.5 * k),
              Tokens.goldDeep.withValues(alpha: 0.25 * k),
            ],
            const [0, 0.45, 1],
          ),
      );
    }
    // The slow shockwave: a gold ring easing out to past the board.
    final u = t / total;
    final e = Curves.easeOutSine.transform(u);
    final radius = bounds.width * (0.05 + 0.85 * e);
    final fade = 1 - Curves.easeIn.transform(u);
    canvas
      ..drawCircle(
        c,
        radius,
        plus
          ..shader = null
          ..style = PaintingStyle.stroke
          ..strokeWidth = board.cell * (0.9 - 0.6 * e)
          ..color = Tokens.gold.withValues(alpha: 0.32 * fade),
      )
      ..drawCircle(
        c,
        radius,
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Color.lerp(
            Tokens.gold,
            Tokens.textHigh,
            0.5,
          )!.withValues(alpha: 0.85 * fade),
      );
  }
}
