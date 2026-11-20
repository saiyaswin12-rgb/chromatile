import 'game_event.dart';
import 'resolution_result.dart';

/// The counters a run's results screen shows (BUILD_PLAN §6.4: lines,
/// prism lines, 7/8 near-misses, gems burst, best streak), accumulated from
/// each accepted move's [ResolutionResult]. Immutable; a new run starts
/// from `RunStats()`.
final class RunStats {
  const RunStats({
    this.placements = 0,
    this.lines = 0,
    this.prismLines = 0,
    this.nearMisses = 0,
    this.gemsFused = 0,
    this.gemsBurst = 0,
    this.bestStreak = 0,
  });

  factory RunStats.fromJson(Map<String, Object?> json) => RunStats(
    placements: json['placements']! as int,
    lines: json['lines']! as int,
    prismLines: json['prismLines']! as int,
    nearMisses: json['nearMisses']! as int,
    gemsFused: json['gemsFused']! as int,
    gemsBurst: json['gemsBurst']! as int,
    bestStreak: json['bestStreak']! as int,
  );

  /// Accepted placements.
  final int placements;

  /// Full lines cleared.
  final int lines;

  /// Prism lines (purity 8) cleared.
  final int prismLines;

  /// Lines cleared at purity 7: one cell short of a Prism line (§4.5).
  final int nearMisses;

  final int gemsFused;
  final int gemsBurst;

  /// The highest streak reached.
  final int bestStreak;

  /// These stats plus [result] (rejected moves change nothing).
  RunStats add(ResolutionResult result) {
    if (!result.accepted) return this;
    var streak = bestStreak;
    for (final e in result.eventsOf<StreakChanged>()) {
      if (e.to > streak) streak = e.to;
    }
    final lines = result.lines;
    return RunStats(
      placements: placements + (result.cellsPlaced > 0 ? 1 : 0),
      lines: this.lines + lines.length,
      prismLines: prismLines + result.prismLines,
      nearMisses: nearMisses + lines.where((l) => l.purity == 7).length,
      gemsFused: gemsFused + result.gemsFused,
      gemsBurst: gemsBurst + result.gemsBurst,
      bestStreak: streak,
    );
  }

  Map<String, Object?> toJson() => {
    'placements': placements,
    'lines': lines,
    'prismLines': prismLines,
    'nearMisses': nearMisses,
    'gemsFused': gemsFused,
    'gemsBurst': gemsBurst,
    'bestStreak': bestStreak,
  };

  @override
  bool operator ==(Object other) =>
      other is RunStats &&
      other.placements == placements &&
      other.lines == lines &&
      other.prismLines == prismLines &&
      other.nearMisses == nearMisses &&
      other.gemsFused == gemsFused &&
      other.gemsBurst == gemsBurst &&
      other.bestStreak == bestStreak;

  @override
  int get hashCode => Object.hash(
    placements,
    lines,
    prismLines,
    nearMisses,
    gemsFused,
    gemsBurst,
    bestStreak,
  );

  @override
  String toString() => 'RunStats(${toJson()})';
}
