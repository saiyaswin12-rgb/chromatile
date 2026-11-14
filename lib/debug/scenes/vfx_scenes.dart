import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/model/chroma_color.dart';
import '../../game/vfx/caustic_overlay.dart';
import '../../game/vfx/gem_renderer.dart';
import '../../game/vfx/prism_piece_renderer.dart';
import '../../theme/skins/block_skin.dart';
import '../../theme/skins/candy_glass.dart';
import '../../theme/skins/skin_atlas.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/kit/sky_background.dart';
import '../scene_harness.dart';

const Map<String, ChromaColor> _letters = {
  'r': ChromaColor.ember,
  'a': ChromaColor.amber,
  'v': ChromaColor.verdant,
  't': ChromaColor.tide,
  'o': ChromaColor.orchid,
};

/// A board drawn the way the game will draw it (S10 scenes): blocks from
/// the atlas, the caustic shimmer over them, Gems and Prism Pieces live.
/// [layout] rows use `R/A/V/T/O` for blocks, a lower-case 2×2 square for a
/// Gem, `*` for a Prism Piece and `.` for empty.
class SceneBoard extends StatefulWidget {
  const SceneBoard({
    required this.layout,
    this.size = 324,
    this.slab = true,
    this.liveShaders = true,
    super.key,
  });

  final List<String> layout;
  final double size;
  final bool slab;

  /// Benchmark switch: draw blocks only (no caustic, sweep or dispersion).
  final bool liveShaders;

  @override
  State<SceneBoard> createState() => _SceneBoardState();
}

class _SceneBoardState extends State<SceneBoard>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(
    (elapsed) => setState(() => _elapsed = elapsed),
  );
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    if (!SceneClock.isFrozen) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final board = CustomPaint(
      size: Size.square(widget.size),
      painter: _BoardPainter(
        widget.layout,
        SceneClock.now(_elapsed),
        MediaQuery.devicePixelRatioOf(context),
        widget.liveShaders,
      ),
    );
    if (!widget.slab) return board;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Tokens.boardSlab,
        borderRadius: BorderRadius.circular(Tokens.boardRadius),
      ),
      child: board,
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.layout, this.time, this.dpr, this.live);

  final List<String> layout;
  final Duration time;
  final double dpr;
  final bool live;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 12.0;
    const gap = Tokens.cellGap;
    final n = layout.length;
    final s = (size.width - 2 * pad - (n - 1) * gap) / n;
    final pitch = s + gap;
    Rect cell(int r, int c) =>
        Rect.fromLTWH(pad + c * pitch, pad + r * pitch, s, s);

    final blocks = <AtlasCell>[];
    final outlines = Path();
    final gems = <(Rect, ChromaColor, int)>[];
    final prisms = <Rect>[];
    final seenGem = <(int, int)>{};
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final ch = layout[r][c];
        if (ch == '*') {
          prisms.add(cell(r, c));
        } else if (_letters[ch.toLowerCase()] case final color?) {
          if (ch == ch.toUpperCase()) {
            final variant = BlockSkin.variantFor(
              r,
              c,
              1 + (r ~/ 2) * 4 + c ~/ 2,
            );
            blocks.add(AtlasCell(cell(r, c), color, variant));
            outlines.addRRect(
              const CandyGlass()
                  .variant(color, variant)
                  .shape(s, cell(r, c).topLeft),
            );
          } else if (!seenGem.contains((r, c))) {
            seenGem.addAll({(r, c), (r, c + 1), (r + 1, c), (r + 1, c + 1)});
            gems.add((
              Rect.fromPoints(
                cell(r, c).topLeft,
                cell(r + 1, c + 1).bottomRight,
              ),
              color,
              gems.length + 1,
            ));
          }
        }
      }
    }

    SkinAtlasCache.instance
        .get(const CandyGlass(), (s * dpr).round())
        .draw(canvas, blocks);
    if (!live) return;
    CausticOverlay.instance?.paint(
      canvas,
      origin: const Offset(pad, pad),
      pitch: pitch,
      cell: s,
      blocks: outlines,
      time: time,
      key: identityHashCode(layout),
    );
    for (final (rect, color, id) in gems) {
      GemRenderer.instance?.paint(canvas, rect, color, time: time, gemId: id);
    }
    for (final (i, rect) in prisms.indexed) {
      PrismPieceRenderer.instance?.paint(
        canvas,
        rect,
        time: time,
        key: ('board', i),
      );
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) =>
      old.time != time ||
      old.layout != layout ||
      old.dpr != dpr ||
      old.live != live;
}

/// Scene `gem_formed`: two gems of different colors among blocks.
class GemFormedScene extends StatelessWidget {
  const GemFormedScene({super.key});

  static const List<String> layout = [
    '........',
    '.RR.....',
    '.RaaA.TT',
    '..aaA.TT',
    'V..A.OO.',
    'VV..ttO.',
    'VVTTtt..',
    '.TTA.RRR',
  ];

  @override
  Widget build(BuildContext context) => const SkyBackground(
    child: Center(child: SceneBoard(layout: layout)),
  );
}

/// Scene `prism_piece_tray`: a mid-game board and the workbench tray with
/// two ordinary pieces and the Prism Piece, so its pull can be judged
/// against everything else on screen.
class PrismPieceTrayScene extends StatelessWidget {
  const PrismPieceTrayScene({super.key});

  @override
  Widget build(BuildContext context) {
    const traySlot = 104.0;
    const tc = 26.0; // tray cell: board cells at the 0.62 tray scale
    return SkyBackground(
      child: Column(
        children: [
          const SizedBox(height: 120),
          const Center(child: SceneBoard(layout: GemFormedScene.layout)),
          const Spacer(),
          // A plain stand-in for the walnut bench (S12/S14 build the real one).
          Container(
            height: 800 * Tokens.trayHeight,
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: Tokens.goldDeep,
                  width: Tokens.brassStrip,
                ),
              ),
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Tokens.benchWoodLight, Tokens.benchWood],
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                SizedBox.square(
                  dimension: traySlot,
                  child: Center(
                    child: SceneBoard(
                      layout: ['R..', 'R..', 'RR.'],
                      size: tc * 3 + 2 * Tokens.cellGap + 24,
                      slab: false,
                    ),
                  ),
                ),
                SizedBox.square(
                  dimension: traySlot,
                  child: Center(
                    child: SceneBoard(
                      layout: ['TT', 'TT'],
                      size: tc * 2 + Tokens.cellGap + 24,
                      slab: false,
                    ),
                  ),
                ),
                SizedBox.square(
                  dimension: traySlot,
                  child: Center(
                    child: SceneBoard(
                      layout: ['*'],
                      size: tc + 24,
                      slab: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Scene `caustic_closeup`: four large blocks so the 8% shimmer can be seen.
class CausticCloseupScene extends StatelessWidget {
  const CausticCloseupScene({super.key});

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Tokens.boardSlab,
    child: Center(
      child: SceneBoard(layout: ['RT', 'VO'], size: 300, slab: false),
    ),
  );
}

/// Scene `vfx_bench` (S10 step 6): a full board, 8 gems and 32 blocks
/// (64 cells), live. Phase 1 `VFX_BENCH` with every live shader, phase 2
/// `BLOCKS_BENCH` with the blocks only; each a 2 s warm-up + 10 s window.
class VfxBenchScene extends StatefulWidget {
  const VfxBenchScene({super.key});

  static const List<String> layout = [
    'rrTTaaVV',
    'rrTTaaVV',
    'OOttRRvv',
    'OOttRRvv',
    'aaVVooTT',
    'aaVVooTT',
    'RRvvAAtt',
    'RRvvAAtt',
  ];

  @override
  State<VfxBenchScene> createState() => _VfxBenchSceneState();
}

class _VfxBenchSceneState extends State<VfxBenchScene>
    with SingleTickerProviderStateMixin {
  static const _phases = ['VFX_BENCH', 'BLOCKS_BENCH'];
  static const _warmUp = Duration(seconds: 2);
  static const _window = Duration(seconds: 10);
  late final Ticker _ticker = createTicker(_onTick);
  final _build = <double>[];
  final _raster = <double>[];
  final _intervals = <double>[];
  final _results = <String>[];
  int _phase = 0;
  Duration _start = Duration.zero;
  Duration _last = Duration.zero;
  Duration _inPhase = Duration.zero;

  bool get _recording =>
      _phase < _phases.length &&
      _inPhase >= _warmUp &&
      _inPhase < _warmUp + _window;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    _inPhase = elapsed - _start;
    if (_recording && _last > Duration.zero) {
      _intervals.add((elapsed - _last).inMicroseconds / 1000);
    }
    _last = elapsed;
    if (_phase < _phases.length && _inPhase >= _warmUp + _window) {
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
    return 'avg ${avg.toStringAsFixed(2)} p90 '
        '${s[((s.length - 1) * 0.9).round()].toStringAsFixed(2)} '
        'max ${s.last.toStringAsFixed(2)} ms (n ${s.length})';
  }

  void _endPhase(Duration elapsed) {
    final janky = _intervals.where((ms) => ms > 25).length;
    final line =
        '${_phases[_phase]} build: ${_stats(_build)} | raster: ${_stats(_raster)} | '
        'interval: ${_stats(_intervals)} | janky $janky/${_intervals.length}';
    debugPrint(line);
    _results.add(line);
    _build.clear();
    _raster.clear();
    _intervals.clear();
    _phase++;
    _start = elapsed;
    _inPhase = Duration.zero;
    if (_phase >= _phases.length) {
      _ticker.stop();
      SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    }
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
    child: Column(
      children: [
        const SizedBox(height: 140),
        Center(
          child: SceneBoard(
            layout: VfxBenchScene.layout,
            liveShaders: _phase == 0,
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(_results.join('\n\n'), style: Typography.caption),
        ),
      ],
    ),
  );
}
