import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';

import '../../../debug/scene_harness.dart';
import 'sky_renderer.dart';
import 'sky_tilt.dart';

/// The Living Sky inside the Flame game (BUILD_PLAN §3.7), drawn behind
/// everything with the same shared [SkyRenderer] as `SkyBackground`.
///
/// [params] is set by gameplay VFX (Prism Clear tint, streak warmth).
class SkyComponent extends Component with HasGameReference<FlameGame> {
  SkyComponent({this.params = const SkyParams(), this.tilt = true})
    : super(priority: -1000);

  SkyParams params;

  /// Use the accelerometer parallax when a sensor exists.
  final bool tilt;

  SkyRenderer? _renderer;
  Duration _elapsed = Duration.zero;
  Offset _parallax = Offset.zero;

  bool get _useTilt => tilt && !SceneClock.isFrozen;

  @override
  Future<void> onLoad() async {
    _renderer = await SkyRenderer.load();
    if (_useTilt) SkyTilt.instance.retain();
  }

  @override
  void onRemove() {
    if (_useTilt) SkyTilt.instance.release();
    super.onRemove();
  }

  @override
  void update(double dt) {
    _elapsed += Duration(microseconds: (dt * 1e6).round());
    if (_useTilt) {
      _parallax = SkyTilt.ease(_parallax, SkyTilt.instance.target, dt);
    }
  }

  @override
  void render(Canvas canvas) {
    final size = game.size;
    _renderer?.paint(
      canvas,
      Size(size.x, size.y),
      time: SceneClock.now(_elapsed),
      params: params.copyWith(parallax: _parallax),
    );
  }
}
