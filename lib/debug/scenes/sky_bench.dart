import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../game/vfx/sky/sky_renderer.dart';
import '../../theme/typography.dart';
import '../../ui/kit/sky_background.dart';

/// Scene `sky_bench` (S08 step 7): the live, unfrozen sky in two phases,
/// each a 2 s warm-up then 10 s of recorded frames:
/// 1. `SKY_BENCH` — the full sky (shader + motes);
/// 2. `BASE_BENCH` — a plain gradient with the same motes, so the shader's
///    own cost is the difference.
/// Each phase prints one line with the build and raster times from
/// [FrameTiming] (where the platform reports them) and the frame intervals
/// seen by a ticker.
class SkyBenchScene extends StatefulWidget {
  const SkyBenchScene({super.key});

  static const Duration warmUp = Duration(seconds: 2);
  static const Duration window = Duration(seconds: 10);

  @override
  State<SkyBenchScene> createState() => _SkyBenchSceneState();
}

class _SkyBenchSceneState extends State<SkyBenchScene>
    with SingleTickerProviderStateMixin {
  static const List<String> _phases = ['SKY_BENCH', 'BASE_BENCH'];

  final List<double> _build = [];
  final List<double> _raster = [];
  final List<double> _intervals = [];
  late final Ticker _ticker = createTicker(_onTick);
  final List<String> _results = [];
  int _phase = 0;
  Duration _phaseStart = Duration.zero;
  Duration _last = Duration.zero;
  Duration _inPhase = Duration.zero;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _ticker.start();
  }

  bool get _recording =>
      _phase < _phases.length &&
      _inPhase >= SkyBenchScene.warmUp &&
      _inPhase < SkyBenchScene.warmUp + SkyBenchScene.window;

  void _onTick(Duration elapsed) {
    _inPhase = elapsed - _phaseStart;
    if (_recording && _last > Duration.zero) {
      _intervals.add((elapsed - _last).inMicroseconds / 1000);
    }
    _last = elapsed;
    if (_inPhase >= SkyBenchScene.warmUp + SkyBenchScene.window) {
      _endPhase(elapsed);
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!_recording) return;
    for (final t in timings) {
      _build.add(t.buildDuration.inMicroseconds / 1000);
      _raster.add(t.rasterDuration.inMicroseconds / 1000);
    }
  }

  static String _stats(List<double> v) {
    if (v.isEmpty) return 'n/a';
    final s = [...v]..sort();
    final avg = s.reduce((a, b) => a + b) / s.length;
    final p90 = s[((s.length - 1) * 0.9).round()];
    return 'avg ${avg.toStringAsFixed(2)} p90 ${p90.toStringAsFixed(2)} '
        'max ${s.last.toStringAsFixed(2)} ms (n ${s.length})';
  }

  void _endPhase(Duration elapsed) {
    final over = _intervals.where((ms) => ms > 16.7 * 1.5).length;
    final line =
        '${_phases[_phase]} build: ${_stats(_build)} | '
        'raster: ${_stats(_raster)} | interval: ${_stats(_intervals)} | '
        'janky $over/${_intervals.length}';
    debugPrint(line);
    _results.add(line);
    _build.clear();
    _raster.clear();
    _intervals.clear();
    _phase++;
    _phaseStart = elapsed;
    _inPhase = Duration.zero;
    if (_phase >= _phases.length) {
      _ticker.stop();
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
      SkyRenderer.instance?.debugPlainGradient = false;
    } else {
      SkyRenderer.instance?.debugPlainGradient = true;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    SkyRenderer.instance?.debugPlainGradient = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SkyBackground(
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          _results.isEmpty ? 'measuring…' : _results.join('\n\n'),
          style: Typography.caption,
        ),
      ),
    ),
  );
}
