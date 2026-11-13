/// Every gameplay number from BUILD_PLAN §2 lives here and nowhere else
/// (§0.4 rule 3). `test/spec/spec_conformance_test.dart` checks it against
/// the spec tables.
///
/// S03 adds the board size the models need; S05 (P1.6) adds the rest of §2
/// (scoring, streak, meter, generator) as tunable instance fields.
final class GameConfig {
  const GameConfig();

  /// Side length of the square board (§2.1: 8×8). Structural, never tuned.
  static const int boardSize = 8;

  /// Number of cells on the board.
  static const int cellCount = boardSize * boardSize;

  /// Number of slots in the tray (§2.4 step 11: deal 3 pieces).
  static const int traySize = 3;
}
