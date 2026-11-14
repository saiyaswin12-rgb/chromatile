import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../theme/typography.dart';
import '../../ui/kit/sky_background.dart';

/// Scene `sky_bench` (S08 step 7): the live, unfrozen sky. After a 2 s
/// warm-up it records 10 s of frames and prints one `SKY_BENCH` line with
/// the build and raster times from [FrameTiming] (where the platform
/// reports them) and the frame intervals seen by a ticker.
class SkyBenchScene extends StatefulWidget {
  const SkyBenchScene({super.key});

  static const Duration warmUp = Duration(seconds: 2);
  static const Duration window = Duration(seconds: 10);

  @override
  State<SkyBenchScene> createState() => _SkyBenchSceneState();
}

class _SkyBenchSceneState extends State<SkyBenchScene>
    with SingleTickerProviderStateMixin {
  final List<double> _build = [];
  final List<double> _raster = [];
  final List<double> _intervals = [];
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;
  String _result = 'measuring…';
  bool _done = false;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _ticker.start();
  }

  bool _recording(Duration elapsed) =>
      elapsed >= SkyBenchScene.warmUp &&
      elapsed < SkyBenchScene.warmUp + SkyBenchScene.window;

  Duration _now = Duration.zero;

  void _onTick(Duration elapsed) {
    _now = elapsed;
    if (_recording(elapsed) && _last > Duration.zero) {
      _intervals.add((elapsed - _last).inMicroseconds / 1000);
    }
    _last = elapsed;
    if (!_done && elapsed >= SkyBenchScene.warmUp + SkyBenchScene.window) {
      _finish();
    }
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!_recording(_now)) return;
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

  void _finish() {
    _done = true;
    _ticker.stop();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    final over = _intervals.where((ms) => ms > 16.7 * 1.5).length;
    _result =
        'SKY_BENCH build: ${_stats(_build)} | raster: ${_stats(_raster)} | '
        'interval: ${_stats(_intervals)} | janky $over/${_intervals.length}';
    debugPrint(_result);
    setState(() {});
  }

  @override
  void dispose() {
    _ticker.dispose();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SkyBackground(
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(_result, style: Typography.caption),
      ),
    ),
  );
}
