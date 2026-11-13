import '../config/game_config.dart';

/// The streak rules (BUILD_PLAN §2.7, §2.4 step 9).
final class StreakTracker {
  const StreakTracker([this.config = const GameConfig()]);

  final GameConfig config;

  /// The streak and miss counter after a turn that [cleared] at least one
  /// line (or not):
  /// - a clear sets `streak += 1` and `miss = 0`;
  /// - no clear sets `miss += 1`, and when `miss >= missLimit` (2) both
  ///   reset to 0.
  ({int streak, int miss}) update({
    required int streak,
    required int miss,
    required bool cleared,
  }) {
    if (cleared) return (streak: streak + 1, miss: 0);
    final missed = miss + 1;
    if (missed >= config.missLimit) return (streak: 0, miss: 0);
    return (streak: streak, miss: missed);
  }
}
