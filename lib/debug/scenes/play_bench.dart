import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/bot/bot_player.dart';
import '../../game/chromatile_game.dart';
import '../../ui/screens/game_screen.dart';
import '../../ui/state/game_session.dart';
import '../scene_harness.dart';

/// Scene `play_bench` (S18 step 4, §4.9, §0.7 rule 5), live: the real game
/// screen while the heuristic bot plays a move every [moveEvery] (clears,
/// floating text, game over and replay included). After a 2 s warm-up it
/// records 20 s of frame timings and prints two lines: `PLAY_BENCH` (every
/// frame) and `CLEAR_BENCH` (frames while a line clear animates, ±250 ms).
class PlayBenchScene extends StatelessWidget {
  const PlayBenchScene({super.key});

  static const Duration moveEvery = Duration(milliseconds: 450);

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [gameSeedProvider.overrideWithValue(SceneHarness.seed)],
    child: Consumer(
      builder: (context, ref, _) =>
          _Bench(game: ref.read(chromatileGameProvider)),
    ),
  );
}

class _Bench extends StatefulWidget {
  const _Bench({required this.game});

  final ChromatileGame game;

  @override
  State<_Bench> createState() => _BenchState();
}

class _BenchState extends State<_Bench> with SingleTickerProviderStateMixin {
  static const _warmUp = Duration(seconds: 2);
  static const _window = Duration(seconds: 20);
  static const _clearMargin = Duration(milliseconds: 250);

  late final Ticker _ticker = createTicker(_onTick);
  // The bot plans each run before the measured window, so its search
  // never shows up as frame cost (it runs on the UI thread).
  final List<List<BotMove>> _plans = [
    for (var i = 0; i < 4; i++) plannedRun(SceneHarness.seed + i),
  ];
  int _run = 0;
  int _step = 0;
  final _all = <(double, double)>[];
  final _clear = <(double, double)>[];
  final _intervals = <double>[];
  Duration _now = Duration.zero;
  Duration _last = Duration.zero;
  Duration _nextMove = _warmUp;
  Duration _clearUntil = -_clearMargin;
  Duration? _overSince;
  int _moves = 0;
  final _notes = <String>[];

  String _context() {
    final g = widget.game;
    return 't=${(_now.inMilliseconds / 1000).toStringAsFixed(2)}s move $_moves '
        'over=${g.state.isOver} results=${g.gameOver.resultsShown} '
        'timelines=${g.player.active} locked=${g.player.isLocked} '
        'newBest=${g.isNewBest}';
  }

  bool _done = false;

  bool get _recording => _now >= _warmUp && _now < _warmUp + _window;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    _now = elapsed;
    if (_recording && _last > Duration.zero) {
      final gap = (elapsed - _last).inMicroseconds / 1000;
      _intervals.add(gap);
      if (gap > 50) {
        _notes.add('gap ${gap.toStringAsFixed(0)} ms at ${_context()}');
      }
    }
    _last = elapsed;
    final game = widget.game;
    if (!game.isLoaded || game.layout == null) return;
    if (game.player.isLocked) _clearUntil = elapsed + _clearMargin;
    if (game.state.isOver) {
      _overSince ??= elapsed;
      // Let the game-over sequence and the card play, then replay.
      if (elapsed - _overSince! > const Duration(milliseconds: 3500)) {
        _overSince = null;
        game.restart();
        _run++;
        _step = 0;
      }
    } else if (elapsed >= _nextMove) {
      _nextMove = elapsed + PlayBenchScene.moveEvery;
      final plan = _plans[_run % _plans.length];
      if (_step < plan.length) {
        final move = plan[_step++];
        game.place(move.slot, move.row, move.col);
        _moves++;
      }
    }
    if (!_done && elapsed >= _warmUp + _window) _finish();
  }

  void _onTimings(List<FrameTiming> timings) {
    if (!_recording) return;
    final clearing = _now <= _clearUntil;
    for (final t in timings) {
      final v = (
        t.buildDuration.inMicroseconds / 1000,
        t.rasterDuration.inMicroseconds / 1000,
      );
      _all.add(v);
      if (v.$1 > 16.6 || v.$2 > 16.6) {
        _notes.add(
          'slow build ${v.$1.toStringAsFixed(1)} raster '
          '${v.$2.toStringAsFixed(1)} ms near ${_context()}',
        );
      }
      if (clearing) _clear.add(v);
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
      '${_line('PLAY_BENCH', _all)} | interval: ${_stats(_intervals)} | '
      'janky $janky/${_intervals.length} | moves $_moves | '
      'peak particles ${widget.game.particles.peak}',
    );
    for (final n in _notes) {
      debugPrint('NOTE_BENCH $n');
    }
    debugPrint(_line('CLEAR_BENCH', _clear));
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

/// The heuristic bot's moves for a whole Classic run from [seed] (the same
/// run `ChromatileGame` plays from `newGame(seed)`), planned headless.
List<BotMove> plannedRun(int seed) => [
  for (final t in BotPlayer.heuristic().play(seed: seed).turns) t.move,
];
