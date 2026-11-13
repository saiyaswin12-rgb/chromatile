import '../config/game_config.dart';

/// The points of one turn, split by source (BUILD_PLAN §2.5). [total] is
/// authoritative; the per-source values are for the score text (§4.5) and
/// are before the streak multiplier.
final class ScoreBreakdown {
  const ScoreBreakdown({
    required this.placement,
    required this.lines,
    required this.linePoints,
    required this.bursts,
    required this.burstCells,
    required this.pristine,
    required this.multiplier,
    required this.total,
  });

  /// Nothing scored (no turn).
  static const ScoreBreakdown zero = ScoreBreakdown(
    placement: 0,
    lines: 0,
    linePoints: [],
    bursts: 0,
    burstCells: 0,
    pristine: 0,
    multiplier: 1,
    total: 0,
  );

  /// Placement points (never multiplied).
  final int placement;

  /// All lines together: `Σ base / n × purityFactor[p]`.
  final double lines;

  /// Each cleared line's share, in the order the purities were given.
  final List<double> linePoints;

  /// Gem Burst points: `Σ 150 × (1 + 0.5 × (d − 1))`.
  final double bursts;

  /// Points for cells removed by bursts.
  final int burstCells;

  /// The Pristine bonus, 0 when the board is not empty.
  final int pristine;

  /// The streak multiplier applied to everything except [placement].
  final double multiplier;

  /// `placement + ⌊(lines + bursts + burstCells + pristine) × multiplier⌋`,
  /// computed exactly (no floating-point drift before the floor).
  final int total;

  Map<String, Object?> toJson() => {
    'placement': placement,
    'lines': lines,
    'linePoints': linePoints,
    'bursts': bursts,
    'burstCells': burstCells,
    'pristine': pristine,
    'multiplier': multiplier,
    'total': total,
  };

  @override
  String toString() => 'ScoreBreakdown(${toJson()})';
}

/// Scores a turn exactly per BUILD_PLAN §2.5.
///
/// Every factor from [GameConfig] is converted to integer basis points
/// (1/10,000) and the whole sum is kept as one integer fraction, so the
/// final floor never suffers from floating-point drift (e.g. 6 lines at
/// 1100/6 each must give exactly 1100). The largest intermediate stays far
/// below 2^53, so the result is identical on the VM and on the web.
final class ScoreCalculator {
  const ScoreCalculator([this.config = const GameConfig()]);

  final GameConfig config;

  static const int _scale = 10000;

  static int _bp(double factor) => (factor * _scale).round();

  /// The points for a turn that placed [cellsPlaced] cells, cleared lines
  /// with the purities [linePurities] in step 6, burst gems at the chain
  /// depths [burstDepths], removed [cellsClearedByBursts] cells by bursts,
  /// left the board [pristine], and has the post-update [streak].
  ScoreBreakdown score({
    required int cellsPlaced,
    List<int> linePurities = const [],
    List<int> burstDepths = const [],
    int cellsClearedByBursts = 0,
    bool pristine = false,
    int streak = 0,
  }) {
    final placement = cellsPlaced * config.placementPointsPerCell;

    // Lines: Σ base/n × factor[p], kept over the denominator n × scale.
    final n = linePurities.length;
    final denomLines = n == 0 ? 1 : n;
    final base = n == 0 ? 0 : config.lineBaseFor(n);
    final lineNums = [
      for (final p in linePurities) base * _bp(config.purityFactorFor(p)),
    ];
    final linesNum = lineNums.fold(0, (a, b) => a + b);

    // Bursts: Σ points × (1 + bonus × (d − 1)), over the denominator scale.
    final bonusBp = _bp(config.gemBurstDepthBonus);
    final burstsNum = burstDepths.fold(
      0,
      (sum, d) => sum + config.gemBurstPoints * (_scale + bonusBp * (d - 1)),
    );

    final burstCells = cellsClearedByBursts * config.burstCellPoints;
    final pristinePoints = pristine ? config.pristineBonus : 0;

    // Everything multiplied, as one fraction over denomLines × scale.
    final preNum =
        linesNum +
        burstsNum * denomLines +
        (burstCells + pristinePoints) * _scale * denomLines;
    final multiplier = config.streakMultiplierFor(streak);
    final bonus = (preNum * _bp(multiplier)) ~/ (denomLines * _scale * _scale);

    return ScoreBreakdown(
      placement: placement,
      lines: linesNum / (denomLines * _scale),
      linePoints: [for (final v in lineNums) v / (denomLines * _scale)],
      bursts: burstsNum / _scale,
      burstCells: burstCells,
      pristine: pristinePoints,
      multiplier: multiplier,
      total: placement + bonus,
    );
  }
}
