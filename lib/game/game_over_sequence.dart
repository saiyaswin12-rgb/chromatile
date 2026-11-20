import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';

import '../core/config/game_config.dart';
import '../core/gen/rng.dart';
import '../core/model/board_state.dart';
import '../core/model/cell.dart';
import '../core/model/gem.dart';
import '../theme/motion.dart';
import '../theme/skins/block_skin.dart';
import '../theme/skins/candy_glass.dart';
import '../theme/skins/skin_atlas.dart';
import 'board/special_cells.dart';
import 'game_layout.dart';
import 'vfx/gem_renderer.dart';

/// The game-over sequence (BUILD_PLAN §4.6), on the game clock: after a
/// short beat the board desaturates over `Motion.gameOverDesaturate`, then
/// its blocks fall away row by row from the bottom
/// (`Motion.gameOverFallStagger` per row, a few ms per cell along the row,
/// so they go one by one), under gravity, spinning and fading; then the
/// results card springs up ([cardRise]). Never abrupt.
///
/// The beat, the in-row step, the fall physics and the card spring are not
/// spec values (D047).
final class GameOverSequence extends ChangeNotifier {
  /// The pause after the last move's effects before the board greys.
  static const Duration beat = Duration(milliseconds: 250);

  /// Within a row, each cell starts this much after its left neighbour.
  static const Duration inRowStep = Duration(milliseconds: 5);

  /// A falling block's life (it fades out over its second half).
  static const Duration fallLife = Duration(milliseconds: 640);

  /// Gravity, in cell sizes per s².
  static const double gravityCells = 34;

  /// The results card starts this long after the last row starts falling.
  static const Duration resultsLead = Duration(milliseconds: 380);

  /// Brightness at full desaturation.
  static const double dimTo = 0.88;

  /// The card's spring (slight overshoot).
  static final SpringDescription cardSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 210,
    ratio: 0.68,
  );

  Duration? _t;
  BoardState _board = BoardState.empty();
  List<_Faller> _fallers = const [];
  Duration _resultsAt = Duration.zero;
  int _started = 0;
  BoardState _remaining = BoardState.empty();

  /// True from the run's end until a new run starts.
  bool get active => _t != null;

  /// Time since the desaturation started (negative during the beat).
  Duration get time => _t ?? Duration.zero;

  /// Board saturation: 1 normally, 0 once desaturated.
  double get saturation {
    final t = _t;
    if (t == null) return 1;
    final u = (t.inMicroseconds / Motion.gameOverDesaturate.inMicroseconds)
        .clamp(0.0, 1.0);
    return 1 - Curves.easeInOut.transform(u);
  }

  /// When the results card starts (from the desaturation start).
  Duration get resultsAt => _resultsAt;

  /// True once the results card is up (or rising).
  bool get resultsShown => _t != null && _t! >= _resultsAt;

  /// Time since the results card started.
  Duration get resultsTime =>
      resultsShown ? _t! - _resultsAt : Duration.zero;

  /// The card's rise, 0 (below the screen) → 1 (in place), with a slight
  /// spring overshoot.
  double get cardRise {
    if (!resultsShown) return 0;
    final sim = SpringSimulation(cardSpring, 0, 1, 0);
    return sim.x(resultsTime.inMicroseconds / 1e6);
  }

  /// Starts the sequence for the final [board], [delay] from now.
  void start(BoardState board, {Duration delay = Duration.zero}) {
    _board = board;
    _t = -(delay + beat);
    _fallers = _build(board);
    _started = 0;
    _remaining = board;
    final last = _fallers.isEmpty
        ? Motion.gameOverDesaturate
        : _fallers.map((f) => f.start).reduce((a, b) => a > b ? a : b);
    _resultsAt = _fallers.isEmpty
        ? Motion.gameOverDesaturate + const Duration(milliseconds: 200)
        : last + resultsLead;
    notifyListeners();
  }

  /// Back to normal play (a new run).
  void reset() {
    if (_t == null) return;
    _t = null;
    _fallers = const [];
    notifyListeners();
  }

  /// Advances by [dt] seconds.
  void update(double dt) {
    final t = _t;
    if (t == null) return;
    _t = t + Duration(microseconds: (dt * 1e6).round());
    // Listeners (the results overlay) follow until the card and its
    // count-up have settled.
    if (_t! < _resultsAt + const Duration(seconds: 3)) notifyListeners();
  }

  /// When row [row], column [col] starts falling (gems: their bottom row).
  static Duration fallStart(int row, int col) =>
      Motion.gameOverDesaturate +
      Motion.gameOverFallStagger * (GameConfig.boardSize - 1 - row) +
      inRowStep * col;

  static List<_Faller> _build(BoardState board) {
    final rng = Rng(7919);
    double rand(double a, double b) => a + (b - a) * rng.nextDouble();
    final out = <_Faller>[];
    final gems = {for (final g in board.gems) g.id: g};
    final seenGems = <int>{};
    for (var r = 0; r < GameConfig.boardSize; r++) {
      for (var c = 0; c < GameConfig.boardSize; c++) {
        final cell = board.cellAt(r, c);
        if (cell.isEmpty) continue;
        final id = cell.gemId;
        if (id != null && !seenGems.add(id)) continue;
        final gem = id == null ? null : gems[id];
        out.add(
          _Faller(
            row: r,
            col: c,
            cell: cell,
            gem: gem,
            start: fallStart(gem == null ? r : gem.row + 1, c),
            vx: rand(-1.2, 1.2),
            vy: rand(-3.5, -1.5),
            spin: rand(1.5, 4) * (rng.nextDouble() < 0.5 ? -1 : 1),
          ),
        );
      }
    }
    return out..sort((a, b) => a.start.compareTo(b.start));
  }

  /// [board] without the pieces that have started falling.
  BoardState remaining(BoardState board) {
    final t = _t;
    if (t == null) return board;
    var n = 0;
    while (n < _fallers.length && _fallers[n].start <= t) {
      n++;
    }
    if (n == _started && identical(board, _board)) return _remaining;
    final updates = <(int, int), Cell>{};
    for (final f in _fallers.take(n)) {
      for (final (r, c) in f.cells) {
        updates[(r, c)] = const Cell.empty();
      }
    }
    _started = n;
    _board = board;
    return _remaining = board.withCells(updates);
  }

  /// Paints the falling pieces (screen coordinates), greyed like the board.
  void paintFalling(
    Canvas canvas,
    GameScreenLayout l,
    double dpr, {
    bool glyphs = false,
  }) {
    final t = _t;
    if (t == null || _fallers.isEmpty || t < _fallers.first.start) return;
    final life = fallLife.inMicroseconds / 1e6;
    final cell = l.cell;
    final blocks = <AtlasCell>[];
    final others = <(_Faller, Rect, double)>[];
    for (final f in _fallers) {
      final s = (t - f.start).inMicroseconds / 1e6;
      if (s < 0) break;
      if (s >= life) continue;
      final offset = Offset(
        f.vx * s * cell,
        (f.vy * s + 0.5 * gravityCells * s * s) * cell,
      );
      final alpha = 1 - ((s / life - 0.45) / 0.55).clamp(0.0, 1.0);
      final gem = f.gem;
      final rect =
          (gem == null
                  ? l.boardLayout.cellRect(f.row, f.col)
                  : l.boardLayout.gemRect(gem))
              .shift(l.board.topLeft + offset);
      if (f.cell.kind == CellKind.block) {
        blocks.add(
          AtlasCell(
            rect,
            f.cell.color!,
            BlockSkin.variantFor(f.row, f.col, f.cell.placementId ?? 0),
            rotation: f.spin * s,
            opacity: alpha,
          ),
        );
      } else {
        others.add((f, rect, alpha));
      }
    }
    if (blocks.isEmpty && others.isEmpty) return;
    canvas.saveLayer(
      Offset.zero & l.screen,
      Paint()..colorFilter = saturationFilter(saturation, brightness: dim),
    );
    if (blocks.isNotEmpty) {
      SkinAtlasCache.instance
          .get(const CandyGlass(), (cell * dpr).round(), glyphs: glyphs)
          .draw(canvas, blocks);
    }
    for (final (f, rect, alpha) in others) {
      canvas.saveLayer(
        rect.inflate(cell),
        Paint()..color = Color.fromRGBO(255, 255, 255, alpha),
      );
      final gem = f.gem;
      if (gem != null) {
        GemRenderer.instance?.paint(
          canvas,
          rect,
          gem.color,
          time: time,
          gemId: gem.id,
        );
      } else {
        SpecialCellAtlas.forCellPx(
          (cell * dpr).round(),
        ).draw(canvas, [(f.cell.kind, rect, (f.row * 3 + f.col) % 2)]);
      }
      canvas.restore();
    }
    canvas.restore();
  }

  /// The brightness that goes with the current [saturation].
  double get dim => 1 - (1 - dimTo) * (1 - saturation);

  /// A color matrix that sets saturation to [s] (1 = unchanged, 0 = grey,
  /// Rec. 709 luma) and scales brightness by [brightness].
  static ColorFilter saturationFilter(double s, {double brightness = 1}) {
    const lr = 0.2126;
    const lg = 0.7152;
    const lb = 0.0722;
    final r = (1 - s) * lr;
    final g = (1 - s) * lg;
    final b = (1 - s) * lb;
    final k = brightness;
    return ColorFilter.matrix([
      (r + s) * k, g * k, b * k, 0, 0, //
      r * k, (g + s) * k, b * k, 0, 0, //
      r * k, g * k, (b + s) * k, 0, 0, //
      0, 0, 0, 1, 0, //
    ]);
  }

  /// The results score count-up: starts 250 ms into the card's rise and
  /// runs for `Motion.countUpFor(score)` with `Motion.countUpCurve`.
  int resultsScore(int score) {
    final s = resultsTime - const Duration(milliseconds: 250);
    if (s <= Duration.zero) return 0;
    final d = Motion.countUpFor(score);
    final u = math.min(1.0, s.inMicroseconds / d.inMicroseconds);
    return (score * Motion.countUpCurve.transform(u)).round();
  }
}

final class _Faller {
  _Faller({
    required this.row,
    required this.col,
    required this.cell,
    required this.gem,
    required this.start,
    required this.vx,
    required this.vy,
    required this.spin,
  });

  final int row;
  final int col;
  final Cell cell;

  /// The whole gem when this is a gem (it falls as one crystal).
  final Gem? gem;
  final Duration start;

  /// Initial velocity in cell sizes per second, and spin in rad/s.
  final double vx;
  final double vy;
  final double spin;

  List<(int, int)> get cells {
    final g = gem;
    if (g == null) return [(row, col)];
    return [
      (g.row, g.col),
      (g.row, g.col + 1),
      (g.row + 1, g.col),
      (g.row + 1, g.col + 1),
    ];
  }
}
