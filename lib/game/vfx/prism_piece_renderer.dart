import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../core/model/chroma_color.dart';
import '../../theme/tokens.dart';
import 'shader_pool.dart';

/// Draws the Prism Piece (BUILD_PLAN §3.5): a clear crystal with a rotating
/// rainbow dispersion (`dispersion.frag`, the 5 chroma colors around a
/// white core) and tiny orbiting sparkles. It must be the most eye-catching
/// object on screen, so it also carries a slowly turning spectral aura and
/// a bright core glow that no block or gem has.
final class PrismPieceRenderer {
  PrismPieceRenderer._(this._pool);

  static Future<PrismPieceRenderer>? _loading;
  static PrismPieceRenderer? _instance;

  /// The shared renderer once [load] has finished, else null.
  static PrismPieceRenderer? get instance => _instance;

  /// Loads the dispersion shader once and warms it up off-screen.
  static Future<PrismPieceRenderer> load() => _loading ??=
      () async {
        final program = await ui.FragmentProgram.fromAsset(
          'shaders/dispersion.frag',
        );
        final renderer = PrismPieceRenderer._(ShaderPool(program, capacity: 8))
          .._warmUp();
        return _instance = renderer;
      }().onError<Object>((e, st) {
        _loading = null; // a failed load can be retried
        Error.throwWithStackTrace(e, st);
      });

  final ShaderPool _pool;

  void _warmUp() {
    final recorder = ui.PictureRecorder();
    paint(
      Canvas(recorder),
      const Rect.fromLTWH(16, 16, 32, 32),
      time: Duration.zero,
      key: -1,
    );
    recorder.endRecording().toImageSync(64, 64).dispose();
  }

  /// Draws a Prism Piece filling the cell [cell] at [time]. [key]
  /// identifies the drawn piece (tray slot, board cell) for its shader.
  void paint(
    Canvas canvas,
    Rect cell, {
    required Duration time,
    Object key = 0,
  }) {
    final t = time.inMicroseconds / 1e6;
    final c = cell.center;
    final s = cell.width;

    // A breathing white glow under everything.
    final breath = 0.5 + 0.5 * math.sin(t * 2.4);
    canvas.drawCircle(
      c,
      s * (1.35 + 0.15 * breath),
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          s * (1.35 + 0.15 * breath),
          [
            Tokens.textHigh.withValues(alpha: 0.62 + 0.18 * breath),
            Tokens.textHigh.withValues(alpha: 0.24),
            Tokens.textHigh.withValues(alpha: 0),
          ],
          const [0, 0.45, 1],
        ),
    );

    // Spectral rays: one soft beam per chroma color, slowly turning, so
    // the piece throws dispersed light around itself (§3.5: the most
    // eye-catching object on screen). Plain gradients only: no blur.
    final reach = s * (2.3 + 0.2 * breath);
    for (final color in ChromaColor.values) {
      final a = t * 0.5 + color.index * 2 * math.pi / 5;
      final dir = Offset(math.cos(a), math.sin(a));
      final side = Offset(-dir.dy, dir.dx) * s * 0.24;
      final tip = c + dir * reach;
      final glow = Tokens.swatch(color).glow;
      canvas.drawPath(
        Path()..addPolygon([c + side, tip, c - side], true),
        Paint()
          ..shader = ui.Gradient.linear(c, tip, [
            glow.withValues(alpha: 0.85),
            glow.withValues(alpha: 0),
          ]),
      );
    }

    // The crystal: rotating dispersion around a white core.
    final shader = _pool.forKey(key);
    var i = 0;
    void f(double x) => shader.setFloat(i++, x);
    void rgb(Color col) {
      f(col.r);
      f(col.g);
      f(col.b);
    }

    f(cell.left);
    f(cell.top);
    f(cell.width);
    f(cell.height);
    f(t);
    f(Tokens.cellRadius);
    for (final color in ChromaColor.values) {
      rgb(Tokens.swatch(color).base);
    }
    rgb(Tokens.textHigh);
    rgb(Tokens.lampWarm);
    canvas.drawRect(cell, Paint()..shader = shader);

    // Tiny orbiting sparkles (4-point stars), twinkling.
    for (var k = 0; k < 4; k++) {
      // 4 sparkles in orbit
      final a = t * 1.3 + k * math.pi / 2;
      final r = s * (0.66 + 0.05 * math.sin(t * 2.1 + k));
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      final twinkle = 0.55 + 0.45 * math.sin(t * 5.3 + k * 1.7);
      _sparkle(
        canvas,
        p,
        s * 0.19 * (0.7 + 0.3 * twinkle),
        0.6 + 0.4 * twinkle,
      );
    }
  }

  static void _sparkle(Canvas canvas, Offset p, double size, double alpha) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final r = i.isEven ? size : size * 0.22;
      final a = -math.pi / 2 + i * math.pi / 4;
      final q = p + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()..color = Tokens.textHigh.withValues(alpha: alpha.clamp(0, 1)),
    );
  }
}
