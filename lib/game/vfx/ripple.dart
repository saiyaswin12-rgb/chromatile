import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../../debug/scene_harness.dart';
import '../../theme/motion.dart';
import '../chromatile_game.dart';

/// One Gem Burst ripple on screen: its [center] and [radius] (logical px)
/// and its progress [time] (0–1 over `Motion.burstRipple`).
typedef Ripple = ({Offset center, double radius, double time});

/// What the post-process draws this frame: up to [RippleEffect.slots]
/// [ripples], and the chromatic aberration's [aberrationCenter] and
/// [aberration] shift (px).
typedef Distortion = ({
  List<Ripple> ripples,
  Offset aberrationCenter,
  double aberration,
});

/// The Gem Burst screen-space distortion (BUILD_PLAN §4.3, `ripple.frag`)
/// with the ripples' center, radius, strength and time and the chromatic
/// aberration, applied to the game layer one of two ways (D051):
/// - **Impeller** (Android, iOS): [filter], an `ImageFilter.shader` on a
///   saveLayer: one GPU pass, the layer never leaves the GPU.
/// - **Web** (CanvasKit has no shader image filters): frozen scenes (the
///   captures) rasterize the layer with `toImageSync` and draw it back
///   through the shader ([paint]), exactly as on Android. CanvasKit reads
///   those pixels back to the CPU (8–40 ms a frame, S20 bench), so live
///   play draws only the wavefront's light and chromatic fringe over the
///   layer ([overlay]) and stays in the §4.9 budget. Web is a development
///   target; the game ships on Android.
final class RippleEffect {
  RippleEffect._(this._shader);

  /// Ripples drawn at once (the shader's uniform slots).
  static const int slots = 4;

  static Future<RippleEffect>? _loading;
  static RippleEffect? _instance;

  /// The shared effect once [load] has finished, else null.
  static RippleEffect? get instance => _instance;

  /// Whether this backend runs the effect as an image filter.
  static bool get usesFilter => ui.ImageFilter.isShaderFilterSupported;

  /// Loads the shader once and warms it up off-screen.
  static Future<RippleEffect> load() => _loading ??=
      () async {
        final program = await ui.FragmentProgram.fromAsset(
          'shaders/ripple.frag',
        );
        final effect = RippleEffect._(program.fragmentShader()).._warmUp();
        return _instance = effect;
      }().onError<Object>((e, st) {
        _loading = null; // a failed load can be retried
        Error.throwWithStackTrace(e, st);
      });

  final ui.FragmentShader _shader;

  // A 1×1 stand-in for the sampler in overlay mode (it samples nothing).
  static final ui.Image _blank = () {
    final r = ui.PictureRecorder();
    Canvas(r).drawRect(
      const Rect.fromLTWH(0, 0, 1, 1),
      Paint()..color = const Color(0x00000000),
    );
    final picture = r.endRecording();
    final image = picture.toImageSync(1, 1);
    picture.dispose();
    return image;
  }();

  void _warmUp() {
    const size = Size(64, 64);
    final Distortion warm = (
      ripples: [(center: const Offset(32, 32), radius: 20, time: 0.3)],
      aberrationCenter: const Offset(32, 32),
      aberration: 2,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (usesFilter) {
      canvas
        ..saveLayer(
          Offset.zero & size,
          Paint()..imageFilter = filter(warm, size, 1, boardWidth: 64),
        )
        ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFF402060))
        ..restore();
    } else {
      final source = ui.PictureRecorder();
      Canvas(
        source,
      ).drawRect(Offset.zero & size, Paint()..color = const Color(0xFF402060));
      final picture = source.endRecording();
      final image = picture.toImageSync(64, 64);
      picture.dispose();
      paint(canvas, image, size, warm, boardWidth: 64);
      image.dispose();
      overlay(canvas, size, warm, boardWidth: 64);
    }
    recorder.endRecording().toImageSync(64, 64).dispose();
  }

  void _setUniforms(
    Size extent,
    Size logical,
    Distortion distortion,
    double boardWidth, {
    bool overlay = false,
  }) {
    final s = _shader
      ..setFloat(0, extent.width)
      ..setFloat(1, extent.height);
    for (var i = 0; i < slots; i++) {
      final r = i < distortion.ripples.length ? distortion.ripples[i] : null;
      final base = 2 + i * 4;
      s
        ..setFloat(base, r?.center.dx ?? 0)
        ..setFloat(base + 1, r?.center.dy ?? 0)
        ..setFloat(base + 2, r?.radius ?? 0)
        ..setFloat(base + 3, r?.time ?? 1);
    }
    s
      ..setFloat(18, Motion.burstRippleStrength * boardWidth)
      ..setFloat(19, Motion.burstRippleWidthBoards * boardWidth)
      ..setFloat(20, distortion.aberrationCenter.dx)
      ..setFloat(21, distortion.aberrationCenter.dy)
      ..setFloat(22, distortion.aberration)
      ..setFloat(23, logical.width)
      ..setFloat(24, logical.height)
      ..setFloat(25, overlay ? 1 : 0);
  }

  /// The image filter for a saveLayer over [size] (logical px) at [dpr]
  /// (Impeller only, [usesFilter]); strength and ring width scale with
  /// [boardWidth] (`Motion.burstRippleStrength` is a fraction of it).
  ui.ImageFilter filter(
    Distortion distortion,
    Size size,
    double dpr, {
    required double boardWidth,
  }) {
    _setUniforms(size * dpr, size, distortion, boardWidth);
    return ui.ImageFilter.shader(_shader);
  }

  /// Draws only the ripples' wavefront light and chromatic fringe over
  /// [size], additively (the web live path: no distortion).
  void overlay(
    Canvas canvas,
    Size size,
    Distortion distortion, {
    required double boardWidth,
  }) {
    if (distortion.ripples.isEmpty) return;
    _setUniforms(size, size, distortion, boardWidth, overlay: true);
    _shader.setImageSampler(0, _blank);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = _shader
        ..blendMode = BlendMode.plus,
    );
  }

  /// Draws [image] (the layer at any pixel ratio) over [size] with
  /// [distortion] (the web path).
  void paint(
    Canvas canvas,
    ui.Image image,
    Size size,
    Distortion distortion, {
    required double boardWidth,
  }) {
    _setUniforms(size, size, distortion, boardWidth);
    _shader.setImageSampler(0, image);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = _shader
        ..filterQuality = FilterQuality.low,
    );
  }
}

/// The game layer (sky, board, tray, effects; not the dragged piece):
/// drawn straight through, except while a Gem Burst distorts it (§4.3),
/// when it goes through [RippleEffect].
class GameLayer extends Component with HasGameReference<ChromatileGame> {
  GameLayer({super.children});

  /// Frames drawn through the post-process (tests, benchmarks).
  int distortedFrames = 0;

  @override
  void renderTree(Canvas canvas) {
    final effect = RippleEffect.instance;
    final l = game.layout;
    final distortion = effect == null || l == null
        ? null
        : game.player.distortion;
    if (distortion == null) {
      super.renderTree(canvas);
      return;
    }
    distortedFrames++;
    final size = l!.screen;
    final boardWidth = l.board.width;
    if (RippleEffect.usesFilter) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()
          ..imageFilter = effect!.filter(
            distortion,
            size,
            game.dpr,
            boardWidth: boardWidth,
          ),
      );
      super.renderTree(canvas);
      canvas.restore();
      return;
    }
    if (!SceneClock.isFrozen) {
      super.renderTree(canvas);
      effect!.overlay(canvas, size, distortion, boardWidth: boardWidth);
      return;
    }
    final ratio = game.dpr;
    final recorder = ui.PictureRecorder();
    final inner = Canvas(recorder)..scale(ratio);
    super.renderTree(inner);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (size.width * ratio).ceil(),
      (size.height * ratio).ceil(),
    );
    picture.dispose();
    effect!.paint(canvas, image, size, distortion, boardWidth: boardWidth);
    image.dispose();
  }
}
