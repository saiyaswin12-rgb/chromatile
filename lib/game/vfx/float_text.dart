import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import 'event_timeline.dart';

/// Paints the floating feedback text of BUILD_PLAN §4.5 on the game canvas
/// (so it shares the effects clock): the "+240" score text with its purity
/// tags, and the "NEW BEST" lettering. Text layouts are cached.
abstract final class FloatText {
  /// The 3 score text sizes, dp (§4.5 says "3 sizes"; values are D047).
  static const Map<ScoreTextSize, double> sizes = {
    ScoreTextSize.small: 22,
    ScoreTextSize.medium: 28,
    ScoreTextSize.large: 36,
  };

  static final Map<String, TextPainter> _cache = {};

  static TextPainter _painter(String text, TextStyle style) {
    final key =
        '$text|${style.fontFamily}|${style.fontSize}|${style.color?.toARGB32()}';
    final cached = _cache[key];
    if (cached != null) return cached;
    if (_cache.length > 48) {
      for (final p in _cache.values) {
        p.dispose();
      }
      _cache.clear();
    }
    return _cache[key] = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
  }

  static String format(int n) {
    final s = n.toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }

  static List<Shadow> _shadows(Color glow) => [
    Shadow(color: Tokens.bgDeep.withValues(alpha: 0.85), blurRadius: 8),
    Shadow(color: glow.withValues(alpha: 0.45), blurRadius: 18),
  ];

  static double _secs(Duration d) => d.inMicroseconds / 1e6;

  /// Paints [cue] [t] seconds after its start, centered above [anchor]
  /// (screen coordinates) and kept inside [screenWidth].
  static void paintScore(
    Canvas canvas,
    ScoreTextCue cue,
    Offset anchor,
    double t, {
    required double screenWidth,
  }) {
    final total = _secs(Motion.floatFade);
    if (t < 0 || t >= total) return;
    final u = t / total;
    final rise = Motion.floatRise * Curves.easeOutCubic.transform(u);
    final alpha = u < 0.45
        ? 1.0
        : 1 - Curves.easeIn.transform((u - 0.45) / 0.55);
    final pop = t < 0.12
        ? 0.7 + 0.3 * Curves.easeOutBack.transform(t / 0.12)
        : 1.0;

    final color = cue.color;
    final glow = color == null ? Tokens.textHigh : Tokens.swatch(color).glow;
    final main = _painter(
      '+${format(cue.points)}',
      Typography.callout.copyWith(
        fontSize: sizes[cue.size],
        color: glow,
        shadows: _shadows(glow),
      ),
    );
    final tags = [
      for (final tag in cue.tags)
        (
          _painter(
            '${tag.purity}/8',
            Typography.displaySemi.copyWith(
              fontSize: 12,
              color: tag.color == null
                  ? Tokens.textHigh
                  : Tokens.swatch(tag.color!).light,
            ),
          ),
          tag.color == null ? Tokens.textMid : Tokens.swatch(tag.color!).glow,
        ),
    ];
    const gap = 6.0;
    const padX = 6.0;
    const padY = 3.0;
    var width = main.width;
    for (final (p, _) in tags) {
      width += gap + p.width + 2 * padX;
    }
    final half = width / 2 + 8;
    final cx = anchor.dx
        .clamp(half, math.max(half, screenWidth - half))
        .toDouble();
    final center = Offset(cx, anchor.dy - rise);

    canvas
      ..saveLayer(
        Rect.fromCenter(
          center: center,
          width: width + 80,
          height: main.height + 80,
        ),
        Paint()..color = Color.fromRGBO(255, 255, 255, alpha),
      )
      ..translate(center.dx, center.dy)
      ..scale(pop)
      // A soft dark backdrop keeps the text readable over bright blocks.
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: width + 20,
            height: main.height * 0.9,
          ),
          Radius.circular(main.height / 2),
        ),
        Paint()
          ..color = Tokens.bgDeep.withValues(alpha: 0.55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
    var x = -width / 2;
    main.paint(canvas, Offset(x, -main.height / 2));
    x += main.width;
    for (final (p, edge) in tags) {
      x += gap;
      final pill = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x,
          -p.height / 2 - padY,
          p.width + 2 * padX,
          p.height + 2 * padY,
        ),
        Radius.circular(p.height / 2 + padY),
      );
      canvas
        ..drawRRect(
          pill,
          Paint()..color = Tokens.bgDeep.withValues(alpha: 0.72),
        )
        ..drawRRect(
          pill,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = edge,
        );
      p.paint(canvas, Offset(x + padX, -p.height / 2));
      x += p.width + 2 * padX;
    }
    canvas.restore();
  }

  /// How far above the score text's anchor "PRISM ×4" sits, dp (D050).
  static const double prismGap = 40;

  /// "PRISM ×4" lettering size, dp (D050).
  static const double prismSize = 26;

  static final Map<String, (TextPainter, TextPainter, TextPainter)>
  _prismCache = {};

  /// Paints "PRISM ×4" (§4.3) [t] seconds after its start, centered at
  /// [anchor]: the line's color (`glow`) with a gold outline over a dark
  /// under-stroke (as "CHAIN ×N"), a scale punch 1.5 → 1.0 (`easeOutBack`,
  /// 200 ms), rising like the score text while it lasts and fading over its
  /// last 250 ms (`Motion.prismText`).
  static void paintPrism(
    Canvas canvas,
    PrismTextCue cue,
    Offset anchor,
    double t, {
    required double screenWidth,
  }) {
    final total = _secs(Motion.prismText);
    if (t < 0 || t >= total) return;
    final sw = Tokens.swatch(cue.color);
    final key = '${cue.label}|${cue.color.name}';
    final (backing, outline, fill) = _prismCache[key] ??= () {
      TextPainter make(TextStyle style) => TextPainter(
        text: TextSpan(text: cue.label, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final base = Typography.callout.copyWith(
        fontSize: prismSize,
        letterSpacing: 1.5,
      );
      return (
        // S24b: a dark under-stroke instead of two blurred text shadows.
        // The text stays on screen through a storm's burst freezes, where
        // re-blurring it every frame cost raster time (as "CHAIN ×N" did).
        make(
          base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 10
              ..strokeJoin = StrokeJoin.round
              ..color = Tokens.bgDeep.withValues(alpha: 0.88),
          ),
        ),
        make(
          base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..strokeJoin = StrokeJoin.round
              ..color = Tokens.gold,
          ),
        ),
        make(base.copyWith(color: Color.lerp(sw.glow, sw.light, 0.35))),
      );
    }();
    final pop = t < 0.2
        ? 1.5 - 0.5 * Curves.easeOutBack.transform(t / 0.2)
        : 1.0;
    final rise =
        Motion.floatRise *
        Curves.easeOutCubic.transform(
          (t / _secs(Motion.floatFade)).clamp(0.0, 1.0),
        );
    final fade = t > total - 0.25 ? (total - t) / 0.25 : 1.0;
    // Clamped on screen at its current (punched) size (S24b).
    final half = fill.width * pop / 2 + 10;
    final cx = anchor.dx
        .clamp(half, math.max(half, screenWidth - half))
        .toDouble();
    final c = Offset(cx, anchor.dy - rise);
    // A layer only while fading out (S24b: an opaque layer is wasted work).
    if (fade < 0.999) {
      canvas.saveLayer(
        Rect.fromCenter(
          center: c,
          width: fill.width * 1.6 + 80,
          height: fill.height * 1.6 + 80,
        ),
        Paint()..color = Color.fromRGBO(255, 255, 255, fade.clamp(0, 1)),
      );
    } else {
      canvas.save();
    }
    canvas
      ..translate(c.dx, c.dy)
      ..scale(pop);
    final at = Offset(-fill.width / 2, -fill.height / 2);
    backing.paint(canvas, at);
    outline.paint(canvas, at);
    fill.paint(canvas, at);
    canvas.restore();
  }

  /// "CHAIN ×N" lettering size for chain wave [depth], dp: 24 at ×2, 4
  /// more per wave, at most 36 (S24b, D058).
  static double chainSize(int depth) =>
      math.min(36, 24 + 4.0 * math.max(0, depth - 2));

  static final Map<
    String,
    (TextPainter, TextPainter, TextPainter, TextPainter)
  >
  _chainCache = {};

  /// Paints "CHAIN ×N" (S24b) [t] seconds after its start, centered at
  /// [anchor]: lettered like "PRISM ×4" (the gem's `glow` with a gold
  /// outline over a dark under-stroke) and bigger at every wave; it punches
  /// 1.45 → 1.0 (`easeOutBack`, 180 ms) under a white flash, stays on
  /// screen at its punched size, rises a little, and fades over the last
  /// 160 ms of `Motion.chainText` unless the next wave's callout replaces
  /// it first ([ChainTextCue.until]).
  static void paintChain(
    Canvas canvas,
    ChainTextCue cue,
    Offset anchor,
    double t, {
    required double screenWidth,
  }) {
    final total = _secs(Motion.chainText);
    if (t < 0 || t >= _secs(cue.until - cue.start)) return;
    final sw = Tokens.swatch(cue.color);
    final key = '${cue.label}|${cue.color.name}';
    final (backing, outline, fill, white) = _chainCache[key] ??= () {
      TextPainter make(TextStyle style) => TextPainter(
        text: TextSpan(text: cue.label, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final base = Typography.callout.copyWith(
        fontSize: chainSize(cue.depth),
        letterSpacing: 1.5,
      );
      return (
        // A dark under-stroke: the callout sits on a bursting gem's
        // white light, where the gold outline alone disappears.
        make(
          base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 10
              ..strokeJoin = StrokeJoin.round
              ..color = Tokens.bgDeep.withValues(alpha: 0.88),
          ),
        ),
        // No blurred shadows (the under-stroke gives the contrast): text
        // blurs re-render every frame of the punch and cost raster time in
        // the busiest frames of a chain (S24b web bench).
        make(
          base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..strokeJoin = StrokeJoin.round
              ..color = Tokens.gold,
          ),
        ),
        make(base.copyWith(color: Color.lerp(sw.glow, sw.light, 0.35))),
        make(base.copyWith(color: Tokens.textHigh)),
      );
    }();
    const punch = 0.18;
    final pop = t < punch
        ? 1.45 - 0.45 * Curves.easeOutBack.transform(t / punch)
        : 1.0;
    final flash = t < 0.12 ? 1 - t / 0.12 : 0.0;
    final rise = 14 * Curves.easeOutCubic.transform((t / total).clamp(0, 1));
    final fade = !cue.cut && t > total - 0.16 ? (total - t) / 0.16 : 1.0;
    // Clamped on screen at its current (punched) size (S24b).
    final half = fill.width * pop / 2 + 10;
    final cx = anchor.dx
        .clamp(half, math.max(half, screenWidth - half))
        .toDouble();
    final c = Offset(cx, anchor.dy - rise);
    final bounds = Rect.fromCenter(
      center: Offset.zero,
      width: fill.width + 24,
      height: fill.height + 24,
    );
    // A layer only while fading out (an opaque layer is wasted work).
    final count = canvas.getSaveCount();
    if (fade < 0.999) {
      canvas.saveLayer(
        bounds.shift(c).inflate(fill.width),
        Paint()..color = Color.fromRGBO(255, 255, 255, fade.clamp(0, 1)),
      );
    } else {
      canvas.save();
    }
    canvas
      ..translate(c.dx, c.dy)
      ..scale(pop);
    final at = Offset(-fill.width / 2, -fill.height / 2);
    backing.paint(canvas, at);
    outline.paint(canvas, at);
    fill.paint(canvas, at);
    if (flash > 0) {
      canvas.saveLayer(
        bounds,
        Paint()..color = Color.fromRGBO(255, 255, 255, 0.75 * flash),
      );
      white.paint(canvas, at);
      canvas.restore();
    }
    canvas.restoreToCount(count);
  }

  /// "PRISTINE" lettering size, dp (D052).
  static const double pristineSize = 40;

  static const String _pristine = 'PRISTINE';
  static List<(TextPainter, TextPainter, TextPainter)>? _pristineLetters;

  // Each letter in three layers: a dark outline with the lamp's glow, the
  // gold glass body (lit from above), and a white specular top band.
  static List<(TextPainter, TextPainter, TextPainter)> _pristineGlyphs() =>
      _pristineLetters ??= [
        for (final ch in _pristine.split(''))
          () {
            TextPainter make(TextStyle style) => TextPainter(
              text: TextSpan(text: ch, style: style),
              textDirection: TextDirection.ltr,
              maxLines: 1,
            )..layout();
            final base = Typography.callout.copyWith(fontSize: pristineSize);
            final h = pristineSize * 1.25;
            return (
              make(
                base.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 4.5
                    ..strokeJoin = StrokeJoin.round
                    ..color = Color.lerp(Tokens.goldDeep, Tokens.bgDeep, 0.55)!,
                  shadows: [
                    Shadow(
                      color: Tokens.bgDeep.withValues(alpha: 0.9),
                      blurRadius: 12,
                    ),
                    Shadow(
                      color: Tokens.lampWarm.withValues(alpha: 0.75),
                      blurRadius: 26,
                    ),
                  ],
                ),
              ),
              make(
                base.copyWith(
                  foreground: Paint()
                    ..shader = ui.Gradient.linear(
                      Offset(0, h * 0.18),
                      Offset(0, h * 0.86),
                      [
                        Color.lerp(Tokens.gold, Tokens.textHigh, 0.55)!,
                        Tokens.gold,
                        Tokens.goldDeep,
                        Color.lerp(Tokens.gold, Tokens.lampWarm, 0.5)!,
                      ],
                      const [0, 0.42, 0.78, 1],
                    ),
                ),
              ),
              make(
                base.copyWith(
                  foreground: Paint()
                    ..shader = ui.Gradient.linear(
                      Offset(0, h * 0.2),
                      Offset(0, h * 0.5),
                      [
                        Tokens.textHigh.withValues(alpha: 0.75),
                        Tokens.textHigh.withValues(alpha: 0),
                      ],
                    ),
                ),
              ),
            );
          }(),
      ];

  /// Paints "PRISTINE" (§4.3) in gold glass [t] seconds after its start,
  /// centered at [center], over `Motion.pristine`: the letters pop in one
  /// after another (1.6 → 1.0, `easeOutBack`), a light sweeps across the
  /// word, and it fades over its last 300 ms (D052).
  static void paintPristine(Canvas canvas, Offset center, double t) {
    final total = _secs(Motion.pristine);
    if (t < 0 || t >= total) return;
    final glyphs = _pristineGlyphs();
    const spacing = 2.0;
    var width = -spacing;
    for (final (_, body, _) in glyphs) {
      width += body.width + spacing;
    }
    final height = glyphs.first.$2.height;
    final fade = t > total - 0.3 ? (total - t) / 0.3 : 1.0;
    canvas.saveLayer(
      Rect.fromCenter(center: center, width: width + 140, height: height + 120),
      Paint()..color = Color.fromRGBO(255, 255, 255, fade.clamp(0, 1)),
    );
    var x = center.dx - width / 2;
    final top = center.dy - height / 2;
    for (final (i, (outline, body, shine)) in glyphs.indexed) {
      final lt = t - 0.055 * i;
      if (lt > 0) {
        final u = (lt / 0.2).clamp(0.0, 1.0);
        final scale = 1.6 - 0.6 * Curves.easeOutBack.transform(u);
        final cx = x + body.width / 2;
        canvas
          ..save()
          ..translate(cx, center.dy)
          ..scale(scale)
          ..translate(-body.width / 2, top - center.dy);
        canvas.saveLayer(
          Rect.fromLTWH(-30, -30, body.width + 60, height + 60),
          Paint()..color = Color.fromRGBO(255, 255, 255, u),
        );
        outline.paint(canvas, Offset.zero);
        body.paint(canvas, Offset.zero);
        shine.paint(canvas, Offset.zero);
        canvas
          ..restore()
          ..restore();
      }
      x += body.width + spacing;
    }
    // A band of light sweeps across the word once the letters are in.
    final sweep = (t - 0.55) / 0.35;
    if (sweep > 0 && sweep < 1) {
      final sx = center.dx - width / 2 - 40 + (width + 80) * sweep;
      canvas.drawRect(
        Rect.fromCenter(center: center, width: width + 60, height: height),
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = ui.Gradient.linear(
            Offset(sx - 36, 0),
            Offset(sx + 36, 0),
            [
              Tokens.textHigh.withValues(alpha: 0),
              Tokens.textHigh.withValues(alpha: 0.8),
              Tokens.textHigh.withValues(alpha: 0),
            ],
            const [0, 0.5, 1],
          ),
      );
    }
    canvas.restore();
  }

  /// Paints "NEW BEST" [t] seconds after its start, centered at [center]:
  /// a gold glass pop (0.6 → 1, `easeOutBack`, 260 ms), a hold, then a
  /// fade over the last 400 ms while it drifts up 12 dp (D047).
  static void paintNewBest(Canvas canvas, Offset center, double t) {
    final total = _secs(NewBestCue.length);
    if (t < 0 || t >= total) return;
    final pop = t < 0.26
        ? 0.6 + 0.4 * Curves.easeOutBack.transform(t / 0.26)
        : 1.0;
    final fade = t > total - 0.4 ? (total - t) / 0.4 : 1.0;
    final drift = 12 * Curves.easeOut.transform(t / total);
    final p = _painter(
      'NEW BEST',
      Typography.callout.copyWith(
        fontSize: 30,
        color: Tokens.gold,
        letterSpacing: 1.5,
        shadows: [
          Shadow(color: Tokens.bgDeep.withValues(alpha: 0.9), blurRadius: 10),
          Shadow(
            color: Tokens.lampWarm.withValues(alpha: 0.65),
            blurRadius: 22,
          ),
        ],
      ),
    );
    final c = center - Offset(0, drift);
    canvas
      ..saveLayer(
        Rect.fromCenter(center: c, width: p.width + 120, height: p.height + 90),
        Paint()..color = Color.fromRGBO(255, 255, 255, fade.clamp(0, 1)),
      )
      ..translate(c.dx, c.dy)
      ..scale(pop);
    p.paint(canvas, Offset(-p.width / 2, -p.height / 2));
    canvas.restore();
  }
}
