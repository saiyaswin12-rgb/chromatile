/// Every gameplay number from BUILD_PLAN §2 lives here and nowhere else
/// (§0.4 rule 3). `test/spec/spec_conformance_test.dart` checks it against
/// the spec tables.
///
/// Structural constants (board and tray size) are statics. Everything that
/// can be tuned (S06b, S24) or overridden by Remote Config (Phase 10) is an
/// instance field: `const GameConfig()` is the spec, and [copyWith] makes an
/// override.
final class GameConfig {
  const GameConfig({
    this.placementPointsPerCell = 1,
    this.lineBase = const [80, 200, 360, 560, 800],
    this.lineBaseSixPlus = 1100,
    this.lineBaseExtraPerLine = 300,
    this.purityFactors = const [1, 1, 1, 1, 1, 1.25, 1.5, 2, 4],
    this.gemBurstPoints = 100,
    this.gemBurstDepthBonus = 0.5,
    this.burstCellPoints = 3,
    this.pristineBonus = 1000,
    this.streakMultipliers = const [1, 1.5, 2, 2.5, 3, 4],
    this.missLimit = 2,
    this.meterSize = 3,
    this.meterChargePerPrismLine = 1,
    this.meterChargeForBurst = 1,
    this.meterChargeForBigClear = 1,
    this.bigClearLines = 3,
    this.dailyMedalThresholds = const [7500, 13000, 20200, 29900],
    this.tierBands = const [
      TierBand(minScore: 0, t1: 0.35, t2: 0.45, t3: 0.20),
      TierBand(minScore: 1500, t1: 0.20, t2: 0.45, t3: 0.35),
      TierBand(minScore: 5000, t1: 0.10, t2: 0.45, t3: 0.45),
    ],
    this.mercyRerolls = 20,
    this.allFitScoreLimit = 1500,
    this.colorBiasProbability = 0.35,
    this.colorBiasSmoothing = 1,
  });

  // ── Structural (§2.1, §2.4 step 11) ───────────────────────────────────────

  /// Side length of the square board (§2.1: 8×8). Structural, never tuned.
  static const int boardSize = 8;

  /// Number of cells on the board.
  static const int cellCount = boardSize * boardSize;

  /// Number of slots in the tray (§2.4 step 11: deal 3 pieces).
  static const int traySize = 3;

  // ── Scoring (§2.5) ────────────────────────────────────────────────────────

  /// Points per placed cell (not multiplied by the streak).
  final int placementPointsPerCell;

  /// Line base for n = 1…5 lines cleared in step 6 (`lineBase[n - 1]`).
  final List<int> lineBase;

  /// Line base for n = 6: `lineBaseSixPlus + lineBaseExtraPerLine × (n − 6)`.
  final int lineBaseSixPlus;
  final int lineBaseExtraPerLine;

  /// Purity factor by purity `p` (index 0–8). Each cleared line is worth
  /// `base / n × purityFactors[p]`.
  final List<double> purityFactors;

  /// Points per burst gem, times `1 + gemBurstDepthBonus × (d − 1)`.
  final int gemBurstPoints;
  final double gemBurstDepthBonus;

  /// Points per cell removed by bursts.
  final int burstCellPoints;

  /// Bonus when the board is completely empty after resolution.
  final int pristineBonus;

  /// Streak multiplier by `min(streak, last index)`, streak after the
  /// update; applies to everything except placement points.
  final List<double> streakMultipliers;

  // ── Streak (§2.7) ─────────────────────────────────────────────────────────

  /// Consecutive turns without a clear that reset the streak.
  final int missLimit;

  // ── Prism Meter (§2.4 step 10) ────────────────────────────────────────────

  /// Charges needed to set `prismPending`.
  final int meterSize;

  /// +1 per Prism line cleared in step 6.
  final int meterChargePerPrismLine;

  /// +1 if at least one Gem burst this turn.
  final int meterChargeForBurst;

  /// +1 if step 6 cleared at least [bigClearLines] lines.
  final int meterChargeForBigClear;
  final int bigClearLines;

  // ── Daily medals (§2.9) ───────────────────────────────────────────────────

  /// Minimum official score for bronze, silver, gold and prism.
  final List<int> dailyMedalThresholds;

  // ── Piece generator (§2.8) ────────────────────────────────────────────────

  /// Tier weights by score band, ascending by [TierBand.minScore].
  final List<TierBand> tierBands;

  /// Whole-deal re-rolls the mercy rule may use.
  final int mercyRerolls;

  /// Below this score (the 0–1,499 band) all 3 pieces must fit.
  final int allFitScoreLimit;

  /// Chance a piece's color is weighted by the board's color counts.
  final double colorBiasProbability;

  /// Added to every color count when weighting by the board.
  final int colorBiasSmoothing;

  // ── Derived helpers ───────────────────────────────────────────────────────

  /// The line base for [n] ≥ 1 lines cleared in step 6.
  int lineBaseFor(int n) {
    if (n < 1) throw RangeError.value(n, 'n', 'at least 1 line');
    if (n <= lineBase.length) return lineBase[n - 1];
    return lineBaseSixPlus + lineBaseExtraPerLine * (n - lineBase.length - 1);
  }

  /// The purity factor for purity [p] (0–8).
  double purityFactorFor(int p) => purityFactors[p];

  /// The streak multiplier for [streak] (after this turn's update).
  double streakMultiplierFor(int streak) =>
      streakMultipliers[streak < streakMultipliers.length
          ? streak
          : streakMultipliers.length - 1];

  /// The tier band that applies at [score].
  TierBand tierBandFor(int score) {
    var band = tierBands.first;
    for (final b in tierBands) {
      if (score >= b.minScore) band = b;
    }
    return band;
  }

  GameConfig copyWith({
    int? placementPointsPerCell,
    List<int>? lineBase,
    int? lineBaseSixPlus,
    int? lineBaseExtraPerLine,
    List<double>? purityFactors,
    int? gemBurstPoints,
    double? gemBurstDepthBonus,
    int? burstCellPoints,
    int? pristineBonus,
    List<double>? streakMultipliers,
    int? missLimit,
    int? meterSize,
    int? meterChargePerPrismLine,
    int? meterChargeForBurst,
    int? meterChargeForBigClear,
    int? bigClearLines,
    List<int>? dailyMedalThresholds,
    List<TierBand>? tierBands,
    int? mercyRerolls,
    int? allFitScoreLimit,
    double? colorBiasProbability,
    int? colorBiasSmoothing,
  }) => GameConfig(
    placementPointsPerCell:
        placementPointsPerCell ?? this.placementPointsPerCell,
    lineBase: lineBase ?? this.lineBase,
    lineBaseSixPlus: lineBaseSixPlus ?? this.lineBaseSixPlus,
    lineBaseExtraPerLine: lineBaseExtraPerLine ?? this.lineBaseExtraPerLine,
    purityFactors: purityFactors ?? this.purityFactors,
    gemBurstPoints: gemBurstPoints ?? this.gemBurstPoints,
    gemBurstDepthBonus: gemBurstDepthBonus ?? this.gemBurstDepthBonus,
    burstCellPoints: burstCellPoints ?? this.burstCellPoints,
    pristineBonus: pristineBonus ?? this.pristineBonus,
    streakMultipliers: streakMultipliers ?? this.streakMultipliers,
    missLimit: missLimit ?? this.missLimit,
    meterSize: meterSize ?? this.meterSize,
    meterChargePerPrismLine:
        meterChargePerPrismLine ?? this.meterChargePerPrismLine,
    meterChargeForBurst: meterChargeForBurst ?? this.meterChargeForBurst,
    meterChargeForBigClear:
        meterChargeForBigClear ?? this.meterChargeForBigClear,
    bigClearLines: bigClearLines ?? this.bigClearLines,
    dailyMedalThresholds: dailyMedalThresholds ?? this.dailyMedalThresholds,
    tierBands: tierBands ?? this.tierBands,
    mercyRerolls: mercyRerolls ?? this.mercyRerolls,
    allFitScoreLimit: allFitScoreLimit ?? this.allFitScoreLimit,
    colorBiasProbability: colorBiasProbability ?? this.colorBiasProbability,
    colorBiasSmoothing: colorBiasSmoothing ?? this.colorBiasSmoothing,
  );
}

/// Piece-tier weights for scores from [minScore] up to the next band
/// (BUILD_PLAN §2.8).
final class TierBand {
  const TierBand({
    required this.minScore,
    required this.t1,
    required this.t2,
    required this.t3,
  });

  final int minScore;
  final double t1;
  final double t2;
  final double t3;

  /// The weights in tier order (T1, T2, T3).
  List<double> get weights => [t1, t2, t3];

  @override
  bool operator ==(Object other) =>
      other is TierBand &&
      other.minScore == minScore &&
      other.t1 == t1 &&
      other.t2 == t2 &&
      other.t3 == t3;

  @override
  int get hashCode => Object.hash(minScore, t1, t2, t3);

  @override
  String toString() => 'TierBand($minScore+: $t1/$t2/$t3)';
}
