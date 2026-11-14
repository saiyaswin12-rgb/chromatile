import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import 'noise_texture.dart';
import 'shader_pool.dart';

/// The Candied Glass caustic shimmer (BUILD_PLAN §3.4 layer 6): soft
/// animated light inside the blocks at 8% on a 6 s loop, a different phase
/// per block. One draw over the whole board, clipped to the block shapes
/// (D039), so its cost doesn't grow with the number of blocks.
final class CausticOverlay {
  CausticOverlay._(this._pool, this._noise);

  static Future<CausticOverlay>? _loading;
  static CausticOverlay? _instance;

  /// Low-power mode turns the shimmer off (§3.4: "off in low-power mode").
  static bool lowPower = false;

  /// The shared overlay once [load] has finished, else null.
  static CausticOverlay? get instance => _instance;

  /// Loads the shader once, binds the shared noise and warms it up.
  static Future<CausticOverlay> load() => _loading ??=
      () async {
        final program = await ui.FragmentProgram.fromAsset(
          'shaders/caustic.frag',
        );
        final noise = await NoiseTexture.load();
        final overlay = CausticOverlay._(
          ShaderPool(program, capacity: 4),
          noise,
        ).._warmUp();
        return _instance = overlay;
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
      origin: Offset.zero,
      pitch: 34,
      cell: 30,
      blocks: Path()..addRect(const Rect.fromLTWH(0, 0, 64, 64)),
      time: Duration.zero,
      key: -1,
    );
    recorder.endRecording().toImageSync(64, 64).dispose();
  }

  /// Draws the shimmer over [blocks] (the union of the block outlines) on a
  /// board whose cell (0, 0) starts at [origin], with cells of [cell] px
  /// every [pitch] px. [key] identifies the board for its shader instance.
  void paint(
    Canvas canvas, {
    required Offset origin,
    required double pitch,
    required double cell,
    required Path blocks,
    required Duration time,
    Object key = 0,
  }) {
    if (lowPower) return;
    final shader = _pool.forKey(key);
    var i = 0;
    void f(double x) => shader.setFloat(i++, x);
    f(origin.dx);
    f(origin.dy);
    f(pitch);
    f(cell);
    f(time.inMicroseconds / 1e6);
    f(Motion.causticPeriod.inMicroseconds / 1e6);
    f(Tokens.causticAlpha);
    f(Tokens.textHigh.r);
    f(Tokens.textHigh.g);
    f(Tokens.textHigh.b);
    f(NoiseTexture.size.toDouble());
    f(NoiseTexture.period.toDouble());
    shader.setImageSampler(0, _noise);
    canvas.save();
    canvas.clipPath(blocks);
    canvas.drawRect(blocks.getBounds(), Paint()..shader = shader);
    canvas.restore();
  }
}
