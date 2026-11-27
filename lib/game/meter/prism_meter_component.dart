import 'dart:ui';

import 'package:flame/components.dart';

import '../../debug/scene_harness.dart';
import '../chromatile_game.dart';
import 'prism_meter_renderer.dart';

/// The Prism Meter in the Flame game (BUILD_PLAN §6.2, P4.2): 3 crystal
/// facets in an arc on the board's top edge. At rest it shows the state's
/// meter (`GameState.meter`, all 3 lit and glowing while `prismPending`);
/// during a move the [EventPlayer] decides (sparks lighting facets,
/// the discharge into the tray). It shakes with the board.
class PrismMeterComponent extends Component
    with HasGameReference<ChromatileGame>, GameLayoutListener {
  PrismMeterComponent();

  PrismMeterGeometry? _geometry;
  Duration _elapsed = Duration.zero;

  /// What the meter showed on the last frame (tests).
  MeterView? lastView;

  @override
  void onMount() {
    super.onMount();
    onLayout();
  }

  @override
  void onLayout() {
    final l = game.layout;
    _geometry = l == null ? null : PrismMeterGeometry.of(l);
  }

  @override
  void update(double dt) {
    _elapsed += Duration(microseconds: (dt * 1e6).round());
  }

  @override
  void render(Canvas canvas) {
    final g = _geometry;
    if (g == null) return;
    final state = game.state;
    final view = game.player.meterView(
      facets: state.prismPending ? 3 : state.meter.clamp(0, 3),
      charged: state.prismPending,
    );
    lastView = view;
    final shake = game.player.shake;
    if (shake != Offset.zero) {
      canvas
        ..save()
        ..translate(shake.dx, shake.dy);
    }
    PrismMeterRenderer.paint(
      canvas,
      g,
      view,
      time: SceneClock.now(_elapsed),
    );
    if (shake != Offset.zero) canvas.restore();
  }
}
