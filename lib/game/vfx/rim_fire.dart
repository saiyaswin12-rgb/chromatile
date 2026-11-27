import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../theme/tokens.dart';
import 'noise_texture.dart';
import 'shader_pool.dart';

/// The ember-fire flow on the board rim at streak 4+ (BUILD_PLAN §4.4,
/// `shaders/rim_fire.frag`): flame tongues lick outward from the slab's
/// edge and flow clockwise around it. One draw over a thin band
/// around the slab (D053).
final class RimFire {
  RimFire._(this._pool, this._noise);

  static Future<RimFire>? _loading;
  static RimFire? _instance;

  /// The shared renderer once [load] has finished, else null.
  static RimFire? get instance => _instance;

  /// Longest flame tongue, in board cells (not a spec value, D053).
  static const double reachCells = 0.6;

  /// Clockwise flow speed, in board cells per second (D053).
  static const double speedCells = 1.6;

  /// Loads the shader once, binds the shared noise and warms it up.
  static Future<RimFire> load() => _loading ??=
      () async {
        final program = await ui.FragmentProgram.fromAsset(
          'shaders/rim_fire.frag',
        );
        final noise = await NoiseTexture.load();
        final fire = RimFire._(ShaderPool(program, capacity: 2), noise)
          .._warmUp();
        return _instance = fire;
      }().onError<Object>((e, st) {
        _loading = null; // a failed load can be retried
        Error.throwWithStackTrace(e, st);
      });

  final ShaderPool _pool;
  final ui.Image _noise;

  void _warmUp() {
    final recorder = ui.PictureRecorder();
    paint(
      Canvas(recorder),
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 20, 200, 200),
        const Radius.circular(Tokens.boardRadius),
      ),
      cell: 30,
      level: 1,
      heat: 1,
      time: Duration.zero,
      key: -1,
    );
    recorder.endRecording().toImageSync(240, 240).dispose();
  }

  /// Draws the fire around [slab] (local coordinates) at strength [level]
  /// (0–1) and [heat] (1 = hot gold, 0 = cooled to ember red), with flames
  /// sized to the board's [cell]. [key] identifies the board.
  void paint(
    Canvas canvas,
    RRect slab, {
    required double cell,
    required double level,
    required double heat,
    required Duration time,
    Object key = 0,
  }) {
    if (level <= 0) return;
    final reach = cell * reachCells;
    final shader = _pool.forKey(key);
    var i = 0;
    void f(double x) => shader.setFloat(i++, x);
    void color(Color c) {
      f(c.r);
      f(c.g);
      f(c.b);
    }

    f(slab.left);
    f(slab.top);
    f(slab.width);
    f(slab.height);
    f(slab.tlRadiusX);
    f(time.inMicroseconds / 1e6);
    f(level.clamp(0, 1));
    f(heat.clamp(0, 1));
    f(reach);
    f(cell * speedCells);
    color(core);
    color(Tokens.gold);
    color(Tokens.amber.base);
    color(emberRed);
    f(NoiseTexture.size.toDouble());
    f(NoiseTexture.period.toDouble());
    shader.setImageSampler(0, _noise);
    // Flames reach out to ~1.8 × reach (embers); inside, only a 3 dp glow.
    canvas.drawDRRect(
      slab.inflate(reach * 1.9),
      slab.deflate(3),
      Paint()..shader = shader,
    );
  }

  /// The hottest flame color: gold whitened toward `textHigh`.
  static final Color core = Color.lerp(Tokens.gold, Tokens.textHigh, 0.6)!;

  /// The coolest flame color: deep ember red pulled toward the amber
  /// chroma's dark stop, a true fire red (not the pink of an ember block).
  static final Color emberRed = Color.lerp(
    Tokens.ember.dark,
    Tokens.amber.dark,
    0.5,
  )!;
}
