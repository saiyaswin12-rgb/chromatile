import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import '../../core/gen/rng.dart';
import '../../debug/scene_harness.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../chromatile_game.dart';
import '../game_layout.dart';
import '../vfx/rim_fire.dart';
import 'streak_display.dart';

/// Paints the combo badge (BUILD_PLAN §4.4): "COMBO ×N" in Unbounded 800
/// at the board's upper-right corner, clear of the Prism Meter on the top
/// edge: a small "COMBO" over a big gold-glass "×N". It punches in (1.3 →
/// 1.0, 180 ms) at each new level, burns hotter from
/// `Motion.rimFireStreak`, and on a streak break cracks and falls apart
/// (D053).
abstract final class ComboBadge {
  /// "×N" and "COMBO" font sizes, in board cells (D053).
  static const double numberCells = 0.86;
  static const double labelCells = 0.30;

  /// The badge's center for layout [l]: above the board's top-right
  /// corner, its bottom 0.12 cell above the slab.
  static Offset centerFor(GameScreenLayout l) =>
      Offset(l.board.right - 1.15 * l.cell, l.board.top - 0.86 * l.cell);

  static final Map<String, _Glyphs> _cache = {};

  static _Glyphs _glyphs(int streak, double cell) {
    final hot = streak >= Motion.rimFireStreak;
    final key = '$streak|${cell.toStringAsFixed(2)}|$hot';
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 16) {
      for (final g in _cache.values) {
        g.dispose();
      }
      _cache.clear();
    }
    return _cache[key] = _Glyphs.make('×$streak', cell, hot: hot);
  }

  static double _secs(Duration d) => d.inMicroseconds / 1e6;

  /// Paints [view] centered at [center] for a board of [cell] dp at
  /// [time] (the hot badge's flicker).
  static void paint(
    Canvas canvas,
    ComboBadgeView view,
    Offset center, {
    required double cell,
    Duration time = Duration.zero,
  }) {
    final g = _glyphs(view.streak, cell);
    final bounds = g.bounds;
    final breakT = view.breakT;
    if (breakT == null) {
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..scale(view.scale);
      _paintWhole(canvas, g, view, time);
      canvas.restore();
      return;
    }

    // §4.4 streak break: cracks spread from an impact point, then the
    // pieces fall away under gravity, turning, and fade. Subtle, quick.
    final total = _secs(Motion.rimCool);
    if (breakT >= total) return;
    final spread = _secs(StreakDisplay.crackSpread);
    final shards = _Shards.of(bounds, view.streak * 7919 + view.breakSeed);
    if (breakT < spread) {
      final u = breakT / spread;
      final shiver = math.sin(breakT * 160) * 1.2 * (1 - u);
      canvas
        ..save()
        ..translate(center.dx + shiver, center.dy);
      _paintWhole(canvas, g, view, time);
      shards.paintCracks(canvas, u, cell);
      canvas.restore();
      return;
    }
    final ft = breakT - spread;
    final fade = 1 - Curves.easeIn.transform(ft / (total - spread));
    canvas.saveLayer(
      Rect.fromCenter(
        center: center + Offset(0, cell * 3),
        width: bounds.width + cell * 6,
        height: bounds.height + cell * 9,
      ),
      Paint()..color = Color.fromRGBO(255, 255, 255, fade.clamp(0, 1)),
    );
    for (final s in shards.pieces) {
      final at =
          center +
          s.velocity * ft +
          Offset(0, 0.5 * Motion.shardGravity * ft * ft);
      canvas
        ..save()
        ..translate(at.dx + s.centroid.dx, at.dy + s.centroid.dy)
        ..rotate(s.spin * ft)
        ..translate(-s.centroid.dx, -s.centroid.dy)
        ..clipPath(s.path);
      _paintWhole(canvas, g, view, time, glow: false);
      // Only the broken edges catch the light (not the piece's outline).
      canvas
        ..drawPath(
          s.edges,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = Tokens.textHigh.withValues(alpha: 0.6),
        )
        ..restore();
    }
    canvas.restore();
  }

  // The badge at the origin: a soft glow behind (brighter on a new level,
  // warmer when hot), "COMBO" on top, the glass "×N" below.
  static void _paintWhole(
    Canvas canvas,
    _Glyphs g,
    ComboBadgeView view,
    Duration time, {
    bool glow = true,
  }) {
    final hot = view.streak >= Motion.rimFireStreak;
    if (glow) _paintGlow(canvas, g, view, hot, time);
    g.label.paint(canvas, g.labelAt);
    g.outline.paint(canvas, g.numberAt);
    g.body.paint(canvas, g.numberAt);
    g.shine.paint(canvas, g.numberAt);
    if (view.punch > 0) _paintFlash(canvas, g, view);
  }

  static void _paintGlow(
    Canvas canvas,
    _Glyphs g,
    ComboBadgeView view,
    bool hot,
    Duration time,
  ) {
    final t = time.inMicroseconds / 1e6;
    final flicker = hot
        ? 0.85 + 0.15 * math.sin(t * 9.1 + math.sin(t * 3.7))
        : 1.0;
    final glow = (hot ? 0.34 : 0.20) * flicker + 0.35 * view.punch;
    final r = g.bounds.longestSide * 0.62;
    canvas.drawCircle(
      g.bounds.center,
      r,
      Paint()
        ..shader = ui.Gradient.radial(g.bounds.center, r, [
          (hot ? Tokens.lampWarm : Tokens.gold).withValues(alpha: glow),
          (hot ? RimFire.emberRed : Tokens.goldDeep).withValues(alpha: 0),
        ]),
    );
  }

  // A new level flashes the glass white as it lands.
  static void _paintFlash(Canvas canvas, _Glyphs g, ComboBadgeView view) {
    canvas.saveLayer(g.bounds.inflate(4), Paint());
    g.body.paint(canvas, g.numberAt);
    canvas
      ..drawRect(
        g.bounds.inflate(4),
        Paint()
          ..blendMode = BlendMode.srcIn
          ..color = Tokens.textHigh.withValues(alpha: 0.6 * view.punch),
      )
      ..restore();
  }

  /// Frees the cached text layouts.
  static void clearCache() {
    for (final g in _cache.values) {
      g.dispose();
    }
    _cache.clear();
  }
}

/// The badge's text layers, laid out once per (number, size, heat).
final class _Glyphs {
  _Glyphs(
    this.label,
    this.outline,
    this.body,
    this.shine,
    this.labelAt,
    this.numberAt,
    this.bounds,
  );

  factory _Glyphs.make(String number, double cell, {required bool hot}) {
    TextPainter make(String text, TextStyle style) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final size = cell * ComboBadge.numberCells;
    final base = Typography.callout.copyWith(fontSize: size, height: 1);
    final h = size;
    final label = make(
      'COMBO',
      Typography.callout.copyWith(
        fontSize: cell * ComboBadge.labelCells,
        height: 1,
        letterSpacing: cell * 0.05,
        color: hot
            ? Color.lerp(Tokens.lampWarm, Tokens.textHigh, 0.45)
            : Color.lerp(Tokens.gold, Tokens.textHigh, 0.45),
        shadows: [
          Shadow(color: Tokens.bgDeep.withValues(alpha: 0.95), blurRadius: 6),
        ],
      ),
    );
    final bodyColors = hot
        ? [RimFire.core, Tokens.gold, Tokens.lampWarm, RimFire.emberRed]
        : [
            Color.lerp(Tokens.gold, Tokens.textHigh, 0.55)!,
            Tokens.gold,
            Tokens.goldDeep,
            Color.lerp(Tokens.gold, Tokens.lampWarm, 0.5)!,
          ];
    final outline = make(
      number,
      base.copyWith(
        foreground: Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell * 0.12
          ..strokeJoin = StrokeJoin.round
          ..color = Color.lerp(
            hot ? RimFire.emberRed : Tokens.goldDeep,
            Tokens.bgDeep,
            0.6,
          )!,
        shadows: [
          Shadow(color: Tokens.bgDeep.withValues(alpha: 0.9), blurRadius: 10),
          Shadow(
            color: (hot ? Tokens.lampWarm : Tokens.gold).withValues(
              alpha: hot ? 0.8 : 0.5,
            ),
            blurRadius: hot ? 22 : 16,
          ),
        ],
      ),
    );
    final body = make(
      number,
      base.copyWith(
        foreground: Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, h * 0.05),
            Offset(0, h * 0.95),
            bodyColors,
            const [0, 0.42, 0.78, 1],
          ),
      ),
    );
    final shine = make(
      number,
      base.copyWith(
        foreground: Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, h * 0.08),
            Offset(0, h * 0.42),
            [
              Tokens.textHigh.withValues(alpha: 0.75),
              Tokens.textHigh.withValues(alpha: 0),
            ],
          ),
      ),
    );
    // Stacked and centered on the origin: the label, a small gap, the
    // number.
    final gap = cell * 0.06;
    final height = label.height + gap + body.height;
    final width = math.max(label.width, body.width);
    final top = -height / 2;
    return _Glyphs(
      label,
      outline,
      body,
      shine,
      Offset(-label.width / 2, top),
      Offset(-body.width / 2, top + label.height + gap),
      Rect.fromCenter(
        center: Offset.zero,
        width: width,
        height: height,
      ).inflate(cell * 0.12),
    );
  }

  final TextPainter label;
  final TextPainter outline;
  final TextPainter body;
  final TextPainter shine;
  final Offset labelAt;
  final Offset numberAt;

  /// Everything drawn, around the origin.
  final Rect bounds;

  void dispose() {
    label.dispose();
    outline.dispose();
    body.dispose();
    shine.dispose();
  }
}

/// One falling piece of a broken badge.
final class _Shard {
  _Shard(this.path, this.edges, this.centroid, this.velocity, this.spin);

  final Path path;

  /// The two crack lines that bound the piece.
  final Path edges;
  final Offset centroid;
  final Offset velocity;
  final double spin;
}

/// The badge's crack pattern: rays from an impact point near the number's
/// upper left cut the badge into wedge pieces (seeded per break).
final class _Shards {
  _Shards(this.impact, this.hits, this.pieces);

  factory _Shards.of(Rect b, int seed) {
    final key = (b, seed);
    final hit = _cache[key];
    if (hit != null) return hit;
    if (_cache.length > 8) _cache.clear();
    final rng = Rng(seed);
    final impact = Offset(
      b.center.dx - b.width * (0.08 + 0.1 * rng.nextDouble()),
      b.center.dy + b.height * (0.05 + 0.1 * rng.nextDouble()),
    );
    const n = 5;
    final a0 = rng.nextDouble() * 2 * math.pi;
    final angles = [
      for (var k = 0; k < n; k++)
        a0 + k * 2 * math.pi / n + (rng.nextDouble() - 0.5) * 0.6,
    ];
    Offset rayHit(double a) {
      final d = Offset(math.cos(a), math.sin(a));
      var t = double.infinity;
      if (d.dx > 1e-9) t = math.min(t, (b.right - impact.dx) / d.dx);
      if (d.dx < -1e-9) t = math.min(t, (b.left - impact.dx) / d.dx);
      if (d.dy > 1e-9) t = math.min(t, (b.bottom - impact.dy) / d.dy);
      if (d.dy < -1e-9) t = math.min(t, (b.top - impact.dy) / d.dy);
      return impact + d * t;
    }

    final hits = [for (final a in angles) rayHit(a)];
    final corners = [b.topLeft, b.topRight, b.bottomRight, b.bottomLeft];
    final pieces = <_Shard>[];
    for (var k = 0; k < n; k++) {
      final from = angles[k];
      final to = k + 1 < n ? angles[k + 1] : angles[0] + 2 * math.pi;
      double rel(Offset p) {
        final a = math.atan2(p.dy - impact.dy, p.dx - impact.dx);
        return from + ((a - from) % (2 * math.pi));
      }

      final inside = corners.where((c) {
        final a = rel(c);
        return a > from && a < to;
      }).toList()..sort((x, y) => rel(x).compareTo(rel(y)));
      final points = [impact, hits[k], ...inside, hits[(k + 1) % n]];
      final path = Path()..addPolygon(points, true);
      var c = Offset.zero;
      for (final p in points) {
        c += p;
      }
      c = c / points.length.toDouble();
      final mid = (from + to) / 2;
      final out = Offset(math.cos(mid), math.sin(mid));
      final speed = 25 + 30 * rng.nextDouble();
      pieces.add(
        _Shard(
          path,
          Path()
            ..moveTo(hits[k].dx, hits[k].dy)
            ..lineTo(impact.dx, impact.dy)
            ..lineTo(hits[(k + 1) % n].dx, hits[(k + 1) % n].dy),
          c,
          out * speed + const Offset(0, -20),
          (rng.nextDouble() < 0.5 ? -1 : 1) * (1 + 1.5 * rng.nextDouble()),
        ),
      );
    }
    return _cache[key] = _Shards(impact, hits, pieces);
  }

  static final Map<(Rect, int), _Shards> _cache = {};

  final Offset impact;
  final List<Offset> hits;
  final List<_Shard> pieces;

  /// The cracks, grown to [u] (0–1) of their length: bright glass lines.
  void paintCracks(Canvas canvas, double u, double cell) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, cell * 0.035)
      ..strokeCap = StrokeCap.round
      ..color = Tokens.textHigh.withValues(alpha: 0.9);
    for (final h in hits) {
      canvas.drawLine(impact, Offset.lerp(impact, h, u)!, paint);
    }
  }
}

/// The combo badge in the Flame game (§4.4): draws `game.streak`'s badge
/// above the board's top-right corner; it shakes with the board.
class ComboBadgeComponent extends Component
    with HasGameReference<ChromatileGame> {
  ComboBadgeComponent();

  Duration _elapsed = Duration.zero;

  /// What the badge showed on the last frame (tests).
  ComboBadgeView? lastView;

  @override
  void update(double dt) {
    _elapsed += Duration(microseconds: (dt * 1e6).round());
  }

  @override
  void render(Canvas canvas) {
    final l = game.layout;
    final view = lastView = game.streak.badge;
    if (l == null || view == null) return;
    final shake = game.player.shake;
    ComboBadge.paint(
      canvas,
      view,
      ComboBadge.centerFor(l) + shake,
      cell: l.cell,
      time: SceneClock.now(_elapsed),
    );
  }
}
