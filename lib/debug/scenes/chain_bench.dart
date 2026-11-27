import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/core.dart';
import '../../game/chromatile_game.dart';
import '../../ui/screens/game_screen.dart';
import '../../ui/state/game_session.dart';
import '../scene_harness.dart';
import 'game_scenes.dart';

/// Scene `chain_bench` (S20 step 7, §4.9 "no frame over 16.6 ms during a
/// 3-depth Gem chain"), live: the real game screen replays the scripted
/// depth-3 chain of [gemBurstState] every [every]. After a 2 s warm-up it
/// records [chains] chains and prints `CHAIN_BENCH` (frames while a chain
/// plays: from its drop until its last timeline ends) and
/// `DISTORT_BENCH` (frames drawn through the ripple post-process).
///
/// [ChainBenchScene.storm] (`storm_bench`, S24 step 3) replays [stormState]
/// instead: the chain starts from a Prism Clear while the streak fire
/// burns, and the lines read `STORM_BENCH` / `STORM_DISTORT_BENCH`. Its
/// `t` (ms) picks a variant to split the cost: `t=1` starts at streak 0
/// (no fire), `t=2` keeps the fire but breaks the Prism line (one block of
/// row 6 is ember).
class ChainBenchScene extends StatelessWidget {
  const ChainBenchScene({super.key}) : storm = false, variant = 0;

  const ChainBenchScene.storm({super.key, this.variant = 0}) : storm = true;

  /// `storm_bench` variant: 0 all, 1 no streak fire, 2 no Prism line.
  final int variant;

  /// Replay [stormState] instead of [gemBurstState].
  final bool storm;

  GameState _initial() {
    if (!storm) return gemBurstState();
    final s = stormState();
    return switch (variant) {
      1 => s.copyWith(streak: 0),
      2 => s.copyWith(
        board: s.board.withCell(
          6,
          7,
          const Cell.block(ChromaColor.ember, placementId: 0),
        ),
      ),
      _ => s,
    };
  }

  static const Duration every = Duration(milliseconds: 2200);
  static const int chains = 8;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      gameSeedProvider.overrideWithValue(SceneHarness.seed),
      gameInitialStateProvider.overrideWithValue(_initial()),
    ],
    child: Consumer(
      builder: (context, ref, _) =>
          _Bench(game: ref.read(chromatileGameProvider), scene: this),
    ),
  );
}

class _Bench extends StatefulWidget {
  const _Bench({required this.game, required this.scene});

  final ChromatileGame game;
  final ChainBenchScene scene;

  @override
  State<_Bench> createState() => _BenchState();
}

class _BenchState extends State<_Bench> with SingleTickerProviderStateMixin {
  static const _warmUp = Duration(seconds: 2);

  late final Ticker _ticker = createTicker(_onTick);
  final _chain = <(double, double)>[];
  final _distorted = <(double, double)>[];
  final _intervals = <double>[];
  Duration _last = Duration.zero;
  Duration _next = _warmUp;
  int _played = 0;
  bool _playing = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _ticker.start();
  }

  Duration _now = Duration.zero;
  Duration _dropAt = Duration.zero;
  final _notes = <String>[];

  String get _where =>
      'chain $_played at ${(_now - _dropAt).inMilliseconds} ms after its '
      'drop (distorting: ${widget.game.player.distortion != null})';

  void _onTick(Duration elapsed) {
    final game = widget.game;
    _now = elapsed;
    if (_playing && _last > Duration.zero) {
      final gap = (elapsed - _last).inMicroseconds / 1000;
      _intervals.add(gap);
      if (gap > 25) _notes.add('gap ${gap.toStringAsFixed(1)} ms $_where');
    }
    _last = elapsed;
    if (!game.isLoaded || game.layout == null || _done) return;
    if (_playing && game.player.active == 0) _playing = false;
    if (elapsed < _next) return;
    if (_played >= ChainBenchScene.chains) {
      _finish();
      return;
    }
    _next = elapsed + ChainBenchScene.every;
    final (slot, row, col) = gemBurstMove;
    game
      ..restartFrom(widget.scene._initial())
      ..player.clear()
      ..place(slot, row, col);
    _played++;
    _playing = true;
    _dropAt = elapsed;
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!_playing) return;
    final distorting = widget.game.player.distortion != null;
    for (final t in timings) {
      final v = (
        t.buildDuration.inMicroseconds / 1000,
        t.rasterDuration.inMicroseconds / 1000,
      );
      _chain.add(v);
      if (distorting) _distorted.add(v);
      if (v.$1 > 16.6 || v.$2 > 16.6) {
        _notes.add(
          'slow build ${v.$1.toStringAsFixed(1)} raster '
          '${v.$2.toStringAsFixed(1)} ms $_where',
        );
      }
    }
  }

  static String _stats(Iterable<double> values) {
    final s = values.toList()..sort();
    if (s.isEmpty) return 'n/a';
    double at(double q) => s[((s.length - 1) * q).round()];
    final avg = s.reduce((a, b) => a + b) / s.length;
    return 'avg ${avg.toStringAsFixed(2)} p95 ${at(0.95).toStringAsFixed(2)} '
        'max ${s.last.toStringAsFixed(2)} ms';
  }

  String _line(String name, List<(double, double)> v) {
    final over = v.where((f) => f.$1 > 16.6 || f.$2 > 16.6).length;
    return '$name build: ${_stats(v.map((f) => f.$1))} | '
        'raster: ${_stats(v.map((f) => f.$2))} | '
        'over 16.6 ms: $over/${v.length}';
  }

  void _finish() {
    _done = true;
    final janky = _intervals.where((ms) => ms > 25).length;
    debugPrint(
      '${_line(widget.scene.storm ? 'STORM_BENCH' : 'CHAIN_BENCH', _chain)} | interval: ${_stats(_intervals)} | '
      'janky $janky/${_intervals.length} | chains $_played | '
      'peak particles ${widget.game.particles.peak} | '
      'distorted frames ${widget.game.gameLayer.distortedFrames}',
    );
    for (final n in _notes) {
      debugPrint('NOTE_BENCH $n');
    }
    debugPrint(
      _line(
        widget.scene.storm ? 'STORM_DISTORT_BENCH' : 'DISTORT_BENCH',
        _distorted,
      ),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const GameScreen();
}
