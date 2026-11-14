import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../../../theme/motion.dart';
import '../../../theme/tokens.dart';

/// Gameplay inputs to the sky (BUILD_PLAN §3.7): the Prism Clear tint, the
/// streak warmth, reduce-motion and the device-tilt parallax.
@immutable
final class SkyParams {
  const SkyParams({
    this.tint,
    this.tintStrength = 0,
    this.warmth = 0,
    this.reducedMotion = false,
    this.parallax = Offset.zero,
  });

  /// Color the sky shifts toward (a Prism Clear's line color), or null.
  final Color? tint;

  /// 0–1: how far toward [tint] (animated by the Prism Clear VFX).
  final double tintStrength;

  /// 0–1: gold warmth for a high streak.
  final double warmth;

  /// Reduce motion: the nebula freezes and half the motes are drawn.
  final bool reducedMotion;

  /// Tilt parallax in dp (each mote depth moves a fraction of it).
  final Offset parallax;

  @override
  bool operator ==(Object other) =>
      other is SkyParams &&
      other.tint == tint &&
      other.tintStrength == tintStrength &&
      other.warmth == warmth &&
      other.reducedMotion == reducedMotion &&
      other.parallax == parallax;

  @override
  int get hashCode =>
      Object.hash(tint, tintStrength, warmth, reducedMotion, parallax);

  SkyParams copyWith({
    Color? tint,
    double? tintStrength,
    double? warmth,
    bool? reducedMotion,
    Offset? parallax,
  }) => SkyParams(
    tint: tint ?? this.tint,
    tintStrength: tintStrength ?? this.tintStrength,
    warmth: warmth ?? this.warmth,
    reducedMotion: reducedMotion ?? this.reducedMotion,
    parallax: parallax ?? this.parallax,
  );
}

/// Paints the Living Sky: `shaders/sky.frag` for the gradient, nebula and
/// lamp haze, then the light motes as one `drawAtlas` call of a pre-baked
/// soft sprite (D036). One shared instance serves the `SkyBackground`
/// widget and the Flame `SkyComponent` ([load]).
///
/// Everything is a pure function of the time it is given, so a frozen
/// `SceneClock` freezes the sky exactly.
final class SkyRenderer {
  SkyRenderer._(this._shader, this._sprite, this._noise) {
    _shader.setImageSampler(0, _noise);
  }

  static Future<SkyRenderer>? _loading;
  static SkyRenderer? _instance;

  /// The shared renderer once [load] has finished, else null.
  static SkyRenderer? get instance => _instance;

  /// Loads the shader, bakes the nebula noise texture and the mote sprite
  /// once; later calls return the same renderer.
  static Future<SkyRenderer> load() => _loading ??= () async {
    final program = await ui.FragmentProgram.fromAsset('shaders/sky.frag');
    final noise = await _bakeNoise();
    final renderer = SkyRenderer._(
      program.fragmentShader(),
      _bakeSprite(),
      noise,
    ).._warmUp();
    return _instance = renderer;
  }();

  /// Draws the sky once off-screen so the GPU pipeline is compiled during
  /// loading, not on the first visible frame (measured: a one-off 0.9 s
  /// stall on web and 2.6 s on the emulator without it; §4.9).
  void _warmUp() {
    final recorder = ui.PictureRecorder();
    paint(Canvas(recorder), const Size(64, 64), time: Duration.zero);
    recorder.endRecording().toImageSync(64, 64).dispose();
  }

  final ui.FragmentShader _shader;
  final ui.Image _sprite;
  final ui.Image _noise;

  /// Benchmark only: draw a plain gradient instead of the shader, so the
  /// shader's own cost can be measured (sky_bench's baseline phase).
  bool debugPlainGradient = false;

  /// Side of the baked noise texture, texels.
  static const int noiseSize = 256;

  /// Noise units per texture tile (the base octave repeats this often).
  static const int noisePeriod = 8;

  /// 5-octave value-noise fbm (amplitudes ½, ¼, …) that tiles every
  /// [noisePeriod] units, baked into the red channel of a
  /// [noiseSize]² texture: the shader reads it instead of computing noise
  /// per pixel (D037). Deterministic: the same texture every run.
  static Future<ui.Image> _bakeNoise() {
    const n = noiseSize;
    final bytes = Uint8List(n * n * 4);
    double lattice(int x, int y, int period) {
      final xi = x % period;
      final yi = y % period;
      final h = math.sin(xi * 127.1 + yi * 311.7 + period * 74.7) * 43758.5453;
      return h - h.floorToDouble();
    }

    double smooth(double f) => f * f * (3 - 2 * f);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        var v = 0.0;
        var amp = 0.5;
        for (var o = 0; o < 5; o++) {
          final period = noisePeriod << o;
          final px = x / n * period;
          final py = y / n * period;
          final ix = px.floor();
          final iy = py.floor();
          final ux = smooth(px - ix);
          final uy = smooth(py - iy);
          final a = lattice(ix, iy, period);
          final b = lattice(ix + 1, iy, period);
          final c = lattice(ix, iy + 1, period);
          final d = lattice(ix + 1, iy + 1, period);
          final top = a + (b - a) * ux;
          final bottom = c + (d - c) * ux;
          v += amp * (top + (bottom - top) * uy);
          amp *= 0.5;
        }
        final i = (y * n + x) * 4;
        // Same 0–0.969 range the shader thresholds were tuned against.
        bytes[i] = (v * 255).round().clamp(0, 255);
        bytes[i + 3] = 255;
      }
    }
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      bytes,
      n,
      n,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  /// The lamp flicker factor at [t] seconds: 1 ± `Tokens.lampFlicker`,
  /// smooth value noise on a `Motion.lampFlickerCycle` period. Computed once
  /// per frame here, not per pixel.
  static double flickerAt(double t) {
    final cycle = Motion.lampFlickerCycle.inMicroseconds / 1e6;
    final p = t / cycle;
    final i = p.floorToDouble();
    final f = p - i;
    double r(double k) {
      final h = math.sin(k * 12.9898 + 4.1) * 43758.5453;
      return h - h.floorToDouble();
    }

    final u = f * f * (3 - 2 * f);
    final n = r(i) + (r(i + 1) - r(i)) * u;
    return 1 + Tokens.lampFlicker * (n * 2 - 1);
  }

  /// Motes drawn normally: the middle of §3.7's 40–60; half in reduce-motion.
  static const int moteCount = (Tokens.motesMin + Tokens.motesMax) ~/ 2;

  // Per depth (far → near): sprite radius (dp), upward speed (dp/s),
  // share of the tilt parallax. Not spec values: the look of the motes.
  static const List<double> _radius = [2.4, 4.0, 7.0];
  static const List<double> _speed = [6, 10, 16];
  static const List<double> _parallaxShare = [0.35, 0.65, 1];

  static const double _spriteSize = 64;

  /// A soft white disc; motes are this sprite tinted per instance.
  static ui.Image _bakeSprite() {
    final recorder = ui.PictureRecorder();
    const r = _spriteSize / 2;
    Canvas(recorder).drawCircle(
      const Offset(r, r),
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(r, r),
          r,
          const [Color(0xFFF4EEFF), Color(0xB3F4EEFF), Color(0x00F4EEFF)],
          const [0, 0.30, 1],
        ),
    );
    return recorder.endRecording().toImageSync(
      _spriteSize.toInt(),
      _spriteSize.toInt(),
    );
  }

  /// Paints the sky into [size] at [time].
  void paint(
    Canvas canvas,
    Size size, {
    required Duration time,
    SkyParams params = const SkyParams(),
  }) {
    if (size.isEmpty) return;
    final t = time.inMicroseconds / 1e6;
    if (debugPlainGradient) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, size.height),
            const [Tokens.bgMid, Tokens.bgDeep],
          ),
      );
    } else {
      _setUniforms(size, t, params);
      canvas.drawRect(Offset.zero & size, Paint()..shader = _shader);
    }
    _paintMotes(canvas, size, t, params);
  }

  void _setUniforms(Size size, double t, SkyParams p) {
    var i = 0;
    void f(double v) => _shader.setFloat(i++, v);
    void rgb(Color c) {
      f(c.r);
      f(c.g);
      f(c.b);
    }

    f(size.width);
    f(size.height);
    f(t);
    // Reduce motion freezes the nebula (§3.7) at a fixed phase.
    f(p.reducedMotion ? 0 : t);
    rgb(Tokens.bgMid);
    rgb(Tokens.bgDeep);
    rgb(Tokens.bgGlow);
    rgb(Tokens.lampWarm);
    rgb(Tokens.gold);
    rgb(p.tint ?? Tokens.bgMid);
    f(p.tint == null ? 0 : p.tintStrength.clamp(0, 1));
    f(p.warmth.clamp(0, 1));
    f(Tokens.nebulaAlpha);
    f(Tokens.lampHazeAlpha);
    f(flickerAt(t));
    f(Motion.nebulaDriftA);
    f(Motion.nebulaDriftB);
    f(p.parallax.dx);
    f(p.parallax.dy);
    f(noiseSize.toDouble());
    f(noisePeriod.toDouble());
  }

  /// A stable pseudo-random value in [0, 1) for mote [i], channel [k].
  static double _h(int i, int k) {
    final x = math.sin(i * 12.9898 + k * 78.233) * 43758.5453;
    return x - x.floorToDouble();
  }

  void _paintMotes(Canvas canvas, Size size, double t, SkyParams p) {
    final count = p.reducedMotion ? moteCount ~/ 2 : moteCount;
    final transforms = <RSTransform>[];
    final rects = <Rect>[];
    final colors = <Color>[];
    const src = Rect.fromLTWH(0, 0, _spriteSize, _spriteSize);
    const margin = 24.0;
    final span = size.height + 2 * margin;
    for (var i = 0; i < count; i++) {
      final depth = i % Tokens.moteDepths;
      final radius = _radius[depth] * (0.8 + 0.4 * _h(i, 4));
      final scale = radius * 2 / _spriteSize;
      // Upward drift, wrapping from the top back to below the bottom.
      final y0 = _h(i, 2) * span;
      final y = (y0 - _speed[depth] * t) % span - margin;
      final sway = math.sin(t * 0.35 + _h(i, 3) * 6.283) * (3 + 2 * depth);
      final x = _h(i, 1) * size.width + sway;
      final shift = p.parallax * _parallaxShare[depth];
      final cx = x + shift.dx;
      final cy = y + shift.dy;
      transforms.add(
        RSTransform.fromComponents(
          rotation: 0,
          scale: scale,
          anchorX: _spriteSize / 2,
          anchorY: _spriteSize / 2,
          translateX: cx,
          translateY: cy,
        ),
      );
      rects.add(src);
      // Dust in lamplight: motes near the top-left lamp sit toward the top
      // of the §3.7 alpha range, far ones toward the bottom (§3.1: every
      // light cue agrees with the one lamp).
      final lampDistance = math.min(
        1,
        Offset(cx, cy).distance / (size.shortestSide * 1.3),
      );
      final lit = 0.35 * _h(i, 5) + 0.65 * (1 - lampDistance);
      final alpha =
          Tokens.moteAlphaMin +
          (Tokens.moteAlphaMax - Tokens.moteAlphaMin) * lit;
      final base = _h(i, 6) < 0.55 ? Tokens.gold : Tokens.textHigh;
      colors.add(base.withValues(alpha: alpha));
    }
    canvas.drawAtlas(
      _sprite,
      transforms,
      rects,
      colors,
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.low,
    );
  }
}
