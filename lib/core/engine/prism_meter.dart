import '../config/game_config.dart';

/// The Prism Meter (BUILD_PLAN §2.4 step 10).
final class PrismMeter {
  const PrismMeter([this.config = const GameConfig()]);

  final GameConfig config;

  /// The charge a turn earns. The three sources add up: +1 per Prism line,
  /// +1 if at least one Gem burst, +1 if step 6 cleared 3 or more lines.
  int chargeFor({
    required int prismLines,
    required int gemsBurst,
    required int linesCleared,
  }) =>
      prismLines * config.meterChargePerPrismLine +
      (gemsBurst > 0 ? config.meterChargeForBurst : 0) +
      (linesCleared >= config.bigClearLines
          ? config.meterChargeForBigClear
          : 0);

  /// Adds [charge] to [meter]. When the meter reaches `meterSize` (3) it
  /// sets `prismPending` and subtracts 3; charges beyond 3 stay in the
  /// meter. The meter fills at most once per turn, and only while no Prism
  /// Piece is already pending: until that piece is dealt, extra charge is
  /// held and fills the meter on the first turn after the deal (D019).
  ({int meter, bool prismPending, bool filled}) apply({
    required int meter,
    required bool prismPending,
    required int charge,
  }) {
    final charged = meter + charge;
    if (!prismPending && charged >= config.meterSize) {
      return (
        meter: charged - config.meterSize,
        prismPending: true,
        filled: true,
      );
    }
    return (meter: charged, prismPending: prismPending, filled: false);
  }
}
