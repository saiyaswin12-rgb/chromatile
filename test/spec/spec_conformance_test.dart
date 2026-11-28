// Spec conformance (BUILD_PLAN §0.4 rule 3, P0.6): asserts that the single
// sources of spec values match the tables in BUILD_PLAN.md.
//   §2 gameplay      → lib/core/config/game_config.dart        (filled in S05)
//   §3 tokens        → lib/theme/tokens.dart                   (filled in S07)
//   §4 motion        → lib/theme/motion.dart                   (filled in S07)
//   §7 monetization  → lib/services/monetization_config.dart   (filled in S45)
// If a test here fails because code changed, the code is wrong. If the spec
// changed, update this test and DECISIONS.md together.
import 'package:chromatile/core/core.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:chromatile/theme/tokens.dart';
import 'package:chromatile/theme/typography.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart' show Color, Offset;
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
      expect(c.gemBurstPoints, 100);
      expect(c.gemBurstDepthBonus, 0.5);
      expect(c.burstCellPoints, 3);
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
        TierBand(minScore: 0, t1: 0.35, t2: 0.45, t3: 0.20),
        TierBand(minScore: 1500, t1: 0.20, t2: 0.45, t3: 0.35),
        TierBand(minScore: 5000, t1: 0.10, t2: 0.45, t3: 0.45),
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
      expect(c.dailyMedalThresholds, [7500, 13000, 20200, 29900]);
    });
  });

  group('§3 tokens', () {
    // '#RRGGBB' of an opaque color (every spec color is opaque).
    String hex(Color c) {
      expect(c.a, 1, reason: 'spec colors are opaque');
      final rgb = c.toARGB32() & 0xFFFFFF;
      return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
    }

    test('§3.2 surface and background tokens', () {
      expect(
        {for (final e in Tokens.surfaces.entries) e.key: hex(e.value)},
        {
          'bgDeep': '#0A0718',
          'bgMid': '#1B1240',
          'bgGlow': '#3B1E6E',
          'boardSlab': '#110C26',
          'boardRim': '#2C2258',
          'cellWell': '#181236',
          'cellWellEdge': '#241B4A',
          'gold': '#F5C86B',
          'goldDeep': '#B8862E',
          'textHigh': '#F4EEFF',
          'textMid': '#B9AEDB',
          'textLow': '#6E6396',
          'danger': '#FF5470',
          'lampWarm': '#FFB877',
          'benchWood': '#2A1A1C',
          'benchWoodLight': '#4A2E2A',
        },
      );
    });

    test('§3.3 chroma palette (base, light, dark, glow)', () {
      const spec = {
        ChromaColor.ember: ['#FF5A5F', '#FFB3A7', '#A3123A', '#FF7A6B'],
        ChromaColor.amber: ['#FFB23F', '#FFE3A1', '#B5560F', '#FFC860'],
        ChromaColor.verdant: ['#2FE39A', '#B4FFD9', '#0B7F5A', '#5CFFB5'],
        ChromaColor.tide: ['#39B9FF', '#B5E8FF', '#1745B5', '#63CCFF'],
        ChromaColor.orchid: ['#B76BFF', '#E5C7FF', '#5B1FB0', '#C98CFF'],
      };
      for (final color in ChromaColor.values) {
        final s = Tokens.swatch(color);
        expect(
          [hex(s.base), hex(s.light), hex(s.dark), hex(s.glow)],
          spec[color],
          reason: color.name,
        );
      }
    });

    test('§3.2 never pure black or white', () {
      final all = [
        ...Tokens.surfaces.values,
        for (final c in ChromaColor.values) ...[
          Tokens.swatch(c).base,
          Tokens.swatch(c).light,
          Tokens.swatch(c).dark,
          Tokens.swatch(c).glow,
        ],
        Tokens.ice,
        Tokens.stoneLight,
        Tokens.stoneDark,
      ];
      for (final c in all) {
        expect(hex(c), isNot(anyOf('#000000', '#FFFFFF')));
      }
    });

    test('§3.4 Candied Glass layers', () {
      expect(Tokens.cellRadius, 0.22);
      expect((Tokens.cellRadiusMin, Tokens.cellRadiusMax), (0.19, 0.25));
      expect(Tokens.cellGap, 4);
      expect(Tokens.castLightAlpha, 0.16);
      expect(Tokens.castLightOffset, const Offset(0.10, 0.14));
      expect(Tokens.castLightBlur, 0.30);
      expect(Tokens.atlasPadding, 0.45);
      expect(Tokens.dropShadowOffset, const Offset(0, 0.06));
      expect(Tokens.dropShadowBlur, 0.12);
      expect(Tokens.dropShadowAlpha, 0.55);
      expect(Tokens.bodyStops, [0, 0.45, 1]);
      expect((Tokens.innerGlowAlpha, Tokens.innerGlowRadius), (0.35, 0.70));
      expect(Tokens.bevelWidth, 0.07);
      expect((Tokens.bevelLightAlpha, Tokens.bevelDarkAlpha), (0.70, 0.80));
      expect(Tokens.specularHeight, 0.30);
      expect(Tokens.specularInset, 0.12);
      expect(Tokens.specularAlpha, 0.55);
      expect(Tokens.specularLampTint, 0.20);
      expect(Tokens.specularLengthJitter, 0.10);
      expect(Tokens.specularTiltJitterDegrees, 4);
      expect(Tokens.causticAlpha, 0.08);
      expect((Tokens.glyphSize, Tokens.glyphAlpha), (0.34, 0.60));
      expect(Tokens.blockVariants, 4);
      expect((Tokens.bubblesMin, Tokens.bubblesMax), (1, 3));
      expect((Tokens.bubbleRadiusMin, Tokens.bubbleRadiusMax), (0.03, 0.06));
      expect(Tokens.bubbleAlpha, 0.35);
      expect((Tokens.swirlAlpha, Tokens.swirlWidth), (0.12, 0.05));
    });

    test('§3.5 special cells', () {
      expect(Tokens.gemFacets, 8);
      expect((Tokens.gemHaloAlphaMin, Tokens.gemHaloAlphaMax), (0.25, 0.45));
      expect((hex(Tokens.ice), Tokens.iceAlpha), ('#CFE9FF', 0.55));
      expect(hex(Tokens.stoneLight), '#3A3352');
      expect(hex(Tokens.stoneDark), '#221C38');
      expect(Tokens.stoneCrackAlpha, 0.80);
      expect(Tokens.wellInnerShadow, 1);
    });

    test('§3.6 board', () {
      expect(Tokens.boardRadius, 28);
      expect(Tokens.boardSheen, 0.06);
      expect(Tokens.boardScratchAlpha, 0.04);
      expect(Tokens.boardLampWashAlpha, 0.10);
      expect((Tokens.rimWidth, Tokens.rimGoldAlpha), (2, 0.20));
      expect((Tokens.boardGlowSize, Tokens.boardGlowAlpha), (40, 0.35));
      expect(Tokens.ghostAlpha, 0.35);
      expect(Tokens.ghostOutlineWidth, 1.5);
      expect(Tokens.previewLineLuminance, 1.20);
    });

    test('§3.7 Living Sky', () {
      expect(Tokens.nebulaAlpha, 0.30);
      expect(Tokens.lampHazeAlpha, 0.12);
      expect(Tokens.lampFlicker, 0.015);
      expect((Tokens.motesMin, Tokens.motesMax), (40, 60));
      expect((Tokens.moteAlphaMin, Tokens.moteAlphaMax), (0.10, 0.35));
      expect(Tokens.moteDepths, 3);
      expect(Tokens.moteTilt, 6);
    });

    test('§3.8 typography, §4.5/§4.7 visual magnitudes', () {
      expect(Typography.display, 'Unbounded');
      expect(Typography.body, 'Outfit');
      expect(Typography.score.fontSize, 44);
      expect(Typography.best.fontSize, 14);
      expect(Tokens.scoreGoldAlpha, 0.30);
      expect(Tokens.dangerWellAlpha, 0.08);
      expect(Tokens.modalBlur, 12);
    });

    test('§6 layout and UI kit', () {
      expect((Tokens.boardMargin, Tokens.boardMaxWidth), (18, 520));
      expect((Tokens.hudHeight, Tokens.trayHeight), (0.12, 0.24));
      expect(Tokens.trayPieceScale, 0.62);
      expect((Tokens.scoreSize, Tokens.bestSize), (44, 14));
      expect(Tokens.brassStrip, 3);
      expect(
        (Tokens.panelRadius, Tokens.panelBlur, Tokens.panelBorder),
        (24, 20, 1),
      );
      expect(Tokens.buttonPressDepth, 3);
      expect((Tokens.attractBlur, Tokens.attractDim), (6, 0.60));
    });
  });

  group('§4 motion', () {
    int ms(Duration d) => d.inMilliseconds;

    test('§4.1 drag & place', () {
      expect(ms(Motion.pickup), 90);
      expect(Motion.pickupCurve, Curves.easeOutCubic);
      expect((Motion.pickupScaleFrom, Motion.pickupScaleTo), (0.62, 1));
      expect((Motion.liftShadowFrom, Motion.liftShadowTo), (0.06, 0.18));
      expect(Motion.fingerOffsetCells, 1.6);
      expect((Motion.dragSpringStiffness, Motion.dragSpringDamping), (900, 60));
      expect(Motion.snapDistanceCells, 0.5);
      expect(ms(Motion.snapLerp), 60);
      expect((ms(Motion.drop), Motion.dropCurve), (120, Curves.easeOutBack));
      expect(Motion.squashKeys, [1, 0.88, 1.06, 1]);
      expect((ms(Motion.squash), ms(Motion.squashStagger)), (160, 12));
      expect(ms(Motion.invalidReturn), 220);
      expect(Motion.invalidReturnCurve, Curves.easeOutQuart);
      expect((ms(Motion.dealStagger), ms(Motion.dealPop)), (70, 380));
      expect(Motion.dealCurve, Curves.elasticOut);
      expect((Motion.dealScaleFrom, Motion.dealScaleTo), (0, 0.62));
    });

    test('§4.2 line clear', () {
      expect(ms(Motion.clearStagger), 18);
      expect((ms(Motion.clearFlash), Motion.clearFlashAlpha), (40, 0.60));
      expect(ms(Motion.clearFade), 200);
      expect(Motion.clearFadeCurve, Curves.easeInCubic);
      expect((Motion.clearScaleTo, Motion.clearRotateDegrees), (1.18, 6));
      expect((Motion.shardsMin, Motion.shardsMax), (6, 10));
      expect(Motion.shardGravity, 1400);
      expect((ms(Motion.shardLifeMin), ms(Motion.shardLifeMax)), (600, 900));
      expect(Motion.clearSparks, 4);
      expect(ms(Motion.lineBeam), 160);
      expect(
        [for (var n = 1; n <= 6; n++) Motion.shakeFor(n)],
        [0, 3, 5, 8, 8, 8],
      );
      expect(ms(Motion.shakeDecay), 220);
    });

    test('§4.3 Color Alchemy VFX', () {
      expect(ms(Motion.fusionSlide), 100);
      expect(Motion.fusionSlideFraction, 0.06);
      expect(ms(Motion.fusionPop), 280);
      expect(Motion.fusionPopCurve, Curves.elasticOut);
      expect(Motion.fusionScaleKeys, [0.8, 1.08, 1]);
      // S24b pacing pass (D058): Prism hitstop 70 → 50 ms; burst hitstop
      // 90 + 30/depth ≤ 180 → 50 + 10/depth ≤ 90 ms.
      expect((ms(Motion.prismHitstop), ms(Motion.prismBeam)), (50, 260));
      expect(
        [for (var d = 1; d <= 6; d++) ms(Motion.burstHitstopFor(d))],
        [50, 60, 70, 80, 90, 90],
      );
      expect(ms(Motion.burstRipple), 450);
      expect(Motion.burstRippleRadiusBoards, 1.5);
      expect(Motion.burstRippleStrength, 0.025);
      expect(ms(Motion.burstBeams), 200);
      expect(Motion.burstAberration, 3);
      expect(ms(Motion.burstAberrationDecay), 250);
      expect(ms(Motion.chainWaveDelay), 80); // S24b: 120 → 80
      expect(Motion.chainPitchSemitones, 2);
      expect(ms(Motion.meterSpark), 280); // S24b: 420 → 280
      expect(ms(Motion.prismArrival), 400); // S24b: 600 → 400
      expect(ms(Motion.pristine), 1200);
      // SESSIONS S21 step 4: the recolor wave, 30 ms per cell (S24b: 40).
      expect(ms(Motion.recolorStagger), 30);
    });

    test('§4.4 streak / combo', () {
      expect(Motion.comboMinStreak, 2);
      expect((Motion.comboPunchFrom, Motion.comboPunchTo), (1.3, 1));
      expect(ms(Motion.comboPunch), 180);
      expect((Motion.rimStreakFrom, Motion.rimStreakTo), (0.20, 1));
      expect(Motion.rimFireStreak, 4);
      expect(ms(Motion.rimCool), 600);
    });

    test('§4.5 score & feedback text', () {
      // min(600, 120 + delta / 4)
      expect(ms(Motion.countUpFor(0)), 120);
      expect(ms(Motion.countUpFor(400)), 220);
      expect(ms(Motion.countUpFor(1920)), 600);
      expect(ms(Motion.countUpFor(50000)), 600);
      expect(Motion.countUpCurve, Curves.easeOutCubic);
      expect((Motion.floatRise, ms(Motion.floatFade)), (60, 700));
      expect(ms(Motion.oddCellFlash), 120);
      expect(Motion.bestChaseWithin, 0.10);
      expect(ms(Motion.dangerPulse), 1200);
      // §6.4 Results: "within 15% of the best score, say how close".
      expect(Motion.resultsCloseWithin, 0.15);
    });

    test('§4.6 game over and §4.7 transitions', () {
      expect(ms(Motion.gameOverDesaturate), 600);
      expect(ms(Motion.gameOverFallStagger), 40);
      expect(ms(Motion.prismWipe), 420);
      expect(ms(Motion.modal), 220);
      expect((Motion.modalScaleFrom, Motion.modalScaleTo), (0.92, 1));
    });

    test('ambient timings from §3.4, §3.5, §3.7, §6.1, §6.3', () {
      expect(ms(Motion.causticPeriod), 6000);
      expect((ms(Motion.gemSweep), ms(Motion.gemHaloPulse)), (2400, 1600));
      expect((Motion.nebulaDriftA, Motion.nebulaDriftB), (0.01, 0.006));
      expect(ms(Motion.lampFlickerCycle), 4000);
      expect(ms(Motion.skyPrismTint), 1200);
      expect(ms(Motion.buttonPress), 80);
      expect(ms(Motion.logoSweep), 5000);
    });
  });

  group('§7 monetization', () {
    test(
      'MonetizationConfig matches §7',
      () {},
      skip: 'Filled in S45 (monetization_config.dart, P9.1)',
    );
  });
}
