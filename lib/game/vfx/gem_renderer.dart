import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../core/model/chroma_color.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import 'shader_pool.dart';

/// Draws Gems (BUILD_PLAN §3.5): one 2-cell crystal, not 4 blocks, made of
/// 8 triangular facets shaded by the top-left lamp in alternating tones,
/// with a pulsing `glow` halo (25–45%, 1.6 s sine) and a diagonal light
/// sweep (`gem_sweep.frag`, every 2.4 s, offset per gem).
final class GemRenderer {
  GemRenderer._(this._sweeps);

  static Future<GemRenderer>? _loading;
  static GemRenderer? _instance;

  /// The shared renderer once [load] has finished, else null.
  static GemRenderer? get instance => _instance;

  /// Loads the sweep shader once and warms it up off-screen.
  static Future<GemRenderer> load() => _loading ??=
      () async {
        final program = await ui.FragmentProgram.fromAsset(
          'shaders/gem_sweep.frag',
        );
        final renderer = GemRenderer._(ShaderPool(program)).._warmUp();
        return _instance = renderer;
      }().onError<Object>((e, st) {
        _loading = null; // a failed load can be retried
        Error.throwWithStackTrace(e, st);
      });

  final ShaderPool _sweeps;

  void _warmUp() {
    final recorder = ui.PictureRecorder();
    paint(
      Canvas(recorder),
      const Rect.fromLTWH(0, 0, 64, 64),
      ChromaColor.tide,
      time: const Duration(milliseconds: 300),
      gemId: -1,
    );
    recorder.endRecording().toImageSync(64, 64).dispose();
  }

  /// The crystal outline in [rect]: an octagon with chamfered corners.
  static Path outline(Rect rect) {
    final v = _vertices(rect);
    return Path()..addPolygon(v, true);
  }

  static List<Offset> _vertices(Rect r) {
    final c = r.width * 0.21;
    return [
      Offset(r.left + c, r.top),
      Offset(r.right - c, r.top),
      Offset(r.right, r.top + c),
      Offset(r.right, r.bottom - c),
      Offset(r.right - c, r.bottom),
      Offset(r.left + c, r.bottom),
      Offset(r.left, r.bottom - c),
      Offset(r.left, r.top + c),
    ];
  }

  /// A per-gem phase in [0, 1) so gems don't pulse or sweep in sync.
  static double phaseFor(int gemId) {
    final x = math.sin(gemId * 91.7 + 12.3) * 43758.5453;
    return x - x.floorToDouble();
  }

  /// Draws the gem of [color] filling [rect] (its 2×2 cells and the gap
  /// between them) at [time].
  void paint(
    Canvas canvas,
    Rect rect,
    ChromaColor color, {
    required Duration time,
    required int gemId,
  }) {
    final sw = Tokens.swatch(color);
    final t = time.inMicroseconds / 1e6;
    final phase = phaseFor(gemId);
    final centre = rect.center;

    // Halo: `glow` pulsing between 25% and 45% on a 1.6 s sine.
    final pulse =
        0.5 +
        0.5 *
            math.sin(2 * math.pi * (t / _seconds(Motion.gemHaloPulse) + phase));
    final halo =
        Tokens.gemHaloAlphaMin +
        (Tokens.gemHaloAlphaMax - Tokens.gemHaloAlphaMin) * pulse;
    canvas.drawCircle(
      centre,
      rect.width * 0.82,
      Paint()
        ..shader = ui.Gradient.radial(
          centre,
          rect.width * 0.82,
          [sw.glow.withValues(alpha: halo), sw.glow.withValues(alpha: 0)],
          const [0.35, 1],
        ),
    );

    // 8 triangular facets from the centre, shaded by the lamp (top-left)
    // and alternating lighter/darker so the cut reads.
    final v = _vertices(rect);
    const lamp = Offset(-math.sqrt1_2, -math.sqrt1_2);
    for (var i = 0; i < 8; i++) {
      final a = v[i];
      final b = v[(i + 1) % 8];
      final mid = (a + b) / 2 - centre;
      final dir = mid / mid.distance;
      final facing = dir.dx * lamp.dx + dir.dy * lamp.dy; // −1…1
      var shade = facing > 0.35
          ? sw.light
          : facing < -0.35
          ? sw.dark
          : sw.base;
      shade = Color.lerp(shade, i.isEven ? sw.light : sw.dark, 0.18)!;
      canvas.drawPath(
        Path()..addPolygon([centre, a, b], true),
        Paint()
          ..shader = ui.Gradient.linear(centre, (a + b) / 2, [
            Color.lerp(shade, sw.glow, 0.35)!,
            shade,
          ]),
      );
    }

    // Crystal lines: centre to each vertex, lit like the bevel.
    final lines = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, rect.width * 0.012)
      ..color = sw.light.withValues(alpha: 0.45);
    for (final p in v) {
      canvas.drawLine(centre, p, lines);
    }

    // Outline bevel: light toward the lamp, dark away from it.
    canvas.drawPath(
      outline(rect),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, rect.width * 0.035)
        ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, [
          sw.light.withValues(alpha: 0.85),
          sw.dark.withValues(alpha: 0.9),
        ]),
    );

    // Light sweep across the crystal, clipped to it.
    final shader = _sweeps.forKey(gemId);
    var i = 0;
    void f(double x) => shader.setFloat(i++, x);
    f(rect.left);
    f(rect.top);
    f(rect.width);
    f(rect.height);
    f(t);
    f(_seconds(Motion.gemSweep));
    f(phase);
    f(Tokens.textHigh.r);
    f(Tokens.textHigh.g);
    f(Tokens.textHigh.b);
    f(0.55);
    canvas.save();
    canvas.clipPath(outline(rect));
    canvas.drawRect(rect, Paint()..shader = shader);
    canvas.restore();
  }

  static double _seconds(Duration d) => d.inMicroseconds / 1e6;
}
