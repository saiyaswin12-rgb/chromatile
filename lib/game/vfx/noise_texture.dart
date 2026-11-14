import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// A tiling fbm noise texture shared by the shaders (sky nebula, caustic
/// shimmer): reading it costs a few texture fetches per pixel instead of
/// computing noise per pixel (D037).
abstract final class NoiseTexture {
  /// Side of the texture, texels.
  static const int size = 256;

  /// Noise units per texture tile (the base octave repeats this often).
  static const int period = 8;

  static Future<ui.Image>? _loading;

  /// The texture, baked once (later calls return the same image).
  static Future<ui.Image> load() => _loading ??= _bake();

  /// 5-octave value-noise fbm (amplitudes ½, ¼, …, range 0–0.969) that
  /// tiles every [period] units, in the red channel of a [size]² RGBA
  /// image. Deterministic: the same texture every run.
  static Future<ui.Image> _bake() {
    const n = size;
    final bytes = Uint8List(n * n * 4);
    double lattice(int x, int y, int p) {
      final h =
          math.sin((x % p) * 127.1 + (y % p) * 311.7 + p * 74.7) * 43758.5453;
      return h - h.floorToDouble();
    }

    double smooth(double f) => f * f * (3 - 2 * f);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        var v = 0.0;
        var amp = 0.5;
        for (var o = 0; o < 5; o++) {
          final p = period << o;
          final px = x / n * p;
          final py = y / n * p;
          final ix = px.floor();
          final iy = py.floor();
          final ux = smooth(px - ix);
          final uy = smooth(py - iy);
          final a = lattice(ix, iy, p);
          final b = lattice(ix + 1, iy, p);
          final c = lattice(ix, iy + 1, p);
          final d = lattice(ix + 1, iy + 1, p);
          final top = a + (b - a) * ux;
          final bottom = c + (d - c) * ux;
          v += amp * (top + (bottom - top) * uy);
          amp *= 0.5;
        }
        final i = (y * n + x) * 4;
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
}
