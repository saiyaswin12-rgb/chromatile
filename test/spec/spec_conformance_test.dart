// Spec conformance (BUILD_PLAN §0.4 rule 3, P0.6): asserts that the single
// sources of spec values match the tables in BUILD_PLAN.md.
//   §2 gameplay      → lib/core/config/game_config.dart        (filled in S05)
//   §3 tokens        → lib/theme/tokens.dart                   (filled in S07)
//   §4 motion        → lib/theme/motion.dart                   (filled in S07)
//   §7 monetization  → lib/services/monetization_config.dart   (filled in S45)
// If a test here fails because code changed, the code is wrong. If the spec
// changed, update this test and DECISIONS.md together.
import 'package:chromatile/core/core.dart';
import 'package:test/test.dart';

void main() {
  group('§2 gameplay', () {
    const c = GameConfig();

    test('§2.1 board and §2.4 step 11 tray size', () {
      expect(GameConfig.boardSize, 8);
      expect(GameConfig.cellCount, 64);
      expect(GameConfig.traySize, 3);
    });

    test('§2.2 exactly 5 colors in rule order', () {
      expect(ChromaColor.values.map((e) => e.name), [
        'ember',
        'amber',
        'verdant',
        'tide',
        'orchid',
      ]);
    });

    test('§2.5 placement points', () {
      expect(c.placementPointsPerCell, 1);
    });

    test('§2.5 line base table', () {
      expect(c.lineBase, [80, 200, 360, 560, 800]);
      expect(c.lineBaseSixPlus, 1100);
      expect(c.lineBaseExtraPerLine, 300);
      // 6+ → 1100 + 300 × (n − 6)
      for (var n = 6; n <= 16; n++) {
        expect(c.lineBaseFor(n), 1100 + 300 * (n - 6), reason: 'n = $n');
      }
    });

    test('§2.5 purity factors', () {
      for (var p = 0; p <= 4; p++) {
        expect(c.purityFactorFor(p), 1, reason: 'p = $p');
      }
      expect(c.purityFactorFor(5), 1.25);
      expect(c.purityFactorFor(6), 1.5);
      expect(c.purityFactorFor(7), 2);
      expect(c.purityFactorFor(8), 4);
    });

    test('§2.5 Gem Burst, Pristine and streak multiplier', () {
      expect(c.gemBurstPoints, 150);
      expect(c.gemBurstDepthBonus, 0.5);
      expect(c.burstCellPoints, 5);
      expect(c.pristineBonus, 1000);
      expect(c.streakMultipliers, [1, 1.5, 2, 2.5, 3, 4]);
    });

    test('§2.7 streak', () {
      expect(c.missLimit, 2);
    });

    test('§2.4 step 10 Prism Meter', () {
      expect(c.meterSize, 3);
      expect(c.meterChargePerPrismLine, 1);
      expect(c.meterChargeForBurst, 1);
      expect(c.meterChargeForBigClear, 1);
      expect(c.bigClearLines, 3);
    });

    test('§2.6 Prism Piece fallback color', () {
      expect(PrismPiece.fallbackColor, ChromaColor.ember);
    });

    test('§2.8 tier weights by score band', () {
      expect(c.tierBands, const [
        TierBand(minScore: 0, t1: 0.55, t2: 0.40, t3: 0.05),
        TierBand(minScore: 1500, t1: 0.35, t2: 0.48, t3: 0.17),
        TierBand(minScore: 5000, t1: 0.25, t2: 0.50, t3: 0.25),
      ]);
      expect(c.tierBandFor(1499).minScore, 0);
      expect(c.tierBandFor(1500).minScore, 1500);
      expect(c.tierBandFor(4999).minScore, 1500);
      expect(c.tierBandFor(5000).minScore, 5000);
    });

    test('§2.8 mercy rule and color bias', () {
      expect(c.mercyRerolls, 20);
      expect(c.allFitScoreLimit, 1500);
      expect(c.colorBiasProbability, 0.35);
      expect(c.colorBiasSmoothing, 1);
    });

    test('§2.9 Daily medal thresholds', () {
      expect(c.dailyMedalThresholds, [1500, 3000, 6000, 10000]);
    });
  });

  group('§3 tokens', () {
    test(
      'Tokens match §3.2 surfaces and §3.3 chroma palette',
      () {},
      skip: 'Filled in S07 (tokens.dart, P2.1)',
    );
  });

  group('§4 motion', () {
    test(
      'Motion matches §4 timings',
      () {},
      skip: 'Filled in S07 (motion.dart, P2.1)',
    );
  });

  group('§7 monetization', () {
    test(
      'MonetizationConfig matches §7',
      () {},
      skip: 'Filled in S45 (monetization_config.dart, P9.1)',
    );
  });
}
