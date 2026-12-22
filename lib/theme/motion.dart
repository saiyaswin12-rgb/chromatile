import 'package:flutter/animation.dart';

import 'tokens.dart';

/// Every timing of BUILD_PLAN §4 (plus the ambient timings of §3 and §6)
/// lives here and nowhere else (§0.4 rule 3);
/// `test/spec/spec_conformance_test.dart` checks it against the spec.
///
/// Durations are `Duration`s, curves are Flutter `Curves`, distances are
/// in dp unless they say "× s" (fractions of the cell size) or "× board".
abstract final class Motion {
  // ── §4.1 Drag & place ───────────────────────────────────────────────────
  /// Pickup: the tray piece scales from the tray scale to 1.0.
  static const Duration pickup = Duration(milliseconds: 90);
  static const Curve pickupCurve = Curves.easeOutCubic;
  static const double pickupScaleFrom = Tokens.trayPieceScale;
  static const double pickupScaleTo = 1;

  /// Pickup lift: shadow offset grows from 0.06·s to 0.18·s.
  static const double liftShadowFrom = 0.06;
  static const double liftShadowTo = 0.18;

  /// The dragged piece is drawn this many cell sizes above the touch.
  static const double fingerOffsetCells = 1.6;

  /// Drag follow: a critically damped spring.
  static const double dragSpringStiffness = 900;
  static const double dragSpringDamping = 60;

  /// The ghost appears within this many cells of a valid spot and lerps in.
  static const double snapDistanceCells = 0.5;
  static const Duration snapLerp = Duration(milliseconds: 60);

  /// Drop into place.
  static const Duration drop = Duration(milliseconds: 120);
  static const Curve dropCurve = Curves.easeOutBack;

  /// Placement squash: 1.0 → 0.88 → 1.06 → 1.0 over 160 ms, with a 12 ms
  /// ripple stagger outward from the drop center.
  static const List<double> squashKeys = [1, 0.88, 1.06, 1];
  static const Duration squash = Duration(milliseconds: 160);
  static const Duration squashStagger = Duration(milliseconds: 12);

  /// Invalid drop: back to the tray slot along an arc.
  static const Duration invalidReturn = Duration(milliseconds: 220);
  static const Curve invalidReturnCurve = Curves.easeOutQuart;

  /// Tray deal: pieces pop in from 0 to the tray scale.
  static const Duration dealStagger = Duration(milliseconds: 70);
  static const Duration dealPop = Duration(milliseconds: 380);
  static const Curve dealCurve = Curves.elasticOut;
  static const double dealScaleFrom = 0;
  static const double dealScaleTo = Tokens.trayPieceScale;

  // ── §4.2 Line clear ─────────────────────────────────────────────────────
  /// Cells clear outward from the placement center, per cell distance.
  static const Duration clearStagger = Duration(milliseconds: 18);

  /// Per cell: a flash, then scale up, rotate and fade out.
  static const Duration clearFlash = Duration(milliseconds: 40);
  static const double clearFlashAlpha = 0.60;
  static const Duration clearFade = Duration(milliseconds: 200);
  static const Curve clearFadeCurve = Curves.easeInCubic;
  static const double clearScaleTo = 1.18;
  static const double clearRotateDegrees = 6;

  /// Glass shards per cell, gravity (px/s²) and lifetime; glow sparks.
  static const int shardsMin = 6;
  static const int shardsMax = 10;
  static const double shardGravity = 1400;
  static const Duration shardLifeMin = Duration(milliseconds: 600);
  static const Duration shardLifeMax = Duration(milliseconds: 900);
  static const int clearSparks = 4;

  /// The line beam sweep.
  static const Duration lineBeam = Duration(milliseconds: 160);

  /// Screen shake, px, by lines cleared (index = lines, capped at 4+).
  static const List<double> shakeByLines = [0, 0, 3, 5, 8];
  static const Duration shakeDecay = Duration(milliseconds: 220);

  /// Shake amplitude for [lines] cleared lines.
  static double shakeFor(int lines) =>
      shakeByLines[lines.clamp(0, shakeByLines.length - 1)];

  // ── §4.3 Color Alchemy VFX ──────────────────────────────────────────────
  /// Gem Fusion: blocks slide 6% toward the center, then the crystal pops
  /// 0.8 → 1.08 → 1.0.
  static const Duration fusionSlide = Duration(milliseconds: 100);
  static const double fusionSlideFraction = 0.06;
  static const Duration fusionPop = Duration(milliseconds: 280);
  static const Curve fusionPopCurve = Curves.elasticOut;
  static const List<double> fusionScaleKeys = [0.8, 1.08, 1];

  /// Prism Clear: hitstop, then the spectral beam. (S24b pacing pass, D058:
  /// the hitstop was 70 ms.)
  static const Duration prismHitstop = Duration(milliseconds: 50);
  static const Duration prismBeam = Duration(milliseconds: 260);

  /// The longest one continuous (nested) freeze may last: the Gem Burst
  /// cap below (not a separate spec value; `Hitstop`, D050).
  static const Duration hitstopCap = burstHitstopMax;

  /// Gem Fusion: the white flash and the `glow` ring shockwave that start
  /// when the slide ends (not spec values, D050).
  static const Duration fusionFlash = Duration(milliseconds: 140);
  static const Duration fusionRing = Duration(milliseconds: 380);

  /// Prism Clear: after the beam's sweep it fades out over this long, and
  /// the "PRISM ×4" text stays this long (not spec values, D050).
  static const Duration prismBeamFade = Duration(milliseconds: 160);
  static const Duration prismText = Duration(milliseconds: 900);

  /// Gem Burst: hitstop 50 ms + 10 ms per extra chain depth, ≤ 90 ms
  /// (S24b pacing pass, D058: was 90 ms + 30 ms, ≤ 180 ms).
  static const Duration burstHitstop = Duration(milliseconds: 50);
  static const Duration burstHitstopPerDepth = Duration(milliseconds: 10);
  static const Duration burstHitstopMax = Duration(milliseconds: 90);

  /// The burst hitstop for chain depth [depth] (1 = first wave).
  static Duration burstHitstopFor(int depth) {
    final ms =
        burstHitstop.inMilliseconds +
        burstHitstopPerDepth.inMilliseconds * (depth - 1).clamp(0, 1 << 20);
    return Duration(milliseconds: ms.clamp(0, burstHitstopMax.inMilliseconds));
  }

  /// Burst ripple distortion: radius grows to 1.5 board widths.
  static const Duration burstRipple = Duration(milliseconds: 450);
  static const double burstRippleRadiusBoards = 1.5;
  static const double burstRippleStrength = 0.025;

  /// The 4 burst beams along the gem's rows and columns.
  static const Duration burstBeams = Duration(milliseconds: 200);

  /// Chromatic aberration, px, decaying.
  static const double burstAberration = 3;
  static const Duration burstAberrationDecay = Duration(milliseconds: 250);

  /// Gem Burst details §4.3 leaves open (not spec values, D051): the
  /// bursting crystal swells and fades out over [burstPop]; the 4 beams
  /// reach the board's edges in the first [burstBeamReach] of their
  /// `burstBeams` and fade over the rest; the ripple's ring half-width is
  /// [burstRippleWidthBoards] board widths.
  static const Duration burstPop = Duration(milliseconds: 150);
  static const double burstPopScale = 1.35;
  static const double burstBeamReach = 0.55;
  static const double burstRippleWidthBoards = 0.09;

  /// A burst's cells leave this much apart per cell of distance from the
  /// gem's 2×2 (a line clear uses [clearStagger]; not a spec value, S24b
  /// D058: bursts used the line stagger, 18 ms).
  static const Duration burstClearStagger = Duration(milliseconds: 12);

  /// Each chain wave is delayed and its sfx pitched up. (S24b, D058: the
  /// delay was 120 ms.)
  static const Duration chainWaveDelay = Duration(milliseconds: 80);

  /// The "CHAIN ×N" callout of a chain wave of depth 2 or more lasts this
  /// long unless the next wave's callout replaces it (not a spec value;
  /// S24b, D058).
  static const Duration chainText = Duration(milliseconds: 650);
  static const int chainPitchSemitones = 2;

  /// Prism Meter charge spark flight. (S24b, D058: was 420 ms.)
  static const Duration meterSpark = Duration(milliseconds: 280);

  /// Prism Piece arrival. (S24b, D058: was 600 ms.)
  static const Duration prismArrival = Duration(milliseconds: 400);

  /// Pristine lettering.
  static const Duration pristine = Duration(milliseconds: 1200);

  /// Prism Piece placement: the recolor wave runs outward from the piece
  /// along its row, this much per cell (SESSIONS S21 step 4; S24b, D058:
  /// was 40 ms), before any fusion or clear plays.
  static const Duration recolorStagger = Duration(milliseconds: 30);

  /// Prism details §4.3 leaves open (not spec values, D052): one block's
  /// hue shift as the wave passes it ([recolorShift]); the Prism crystal
  /// melting into its block as it lands ([prismMorph]); a facet filling
  /// with light and its ping ([meterFacetFill], [meterPing]); the spark
  /// leaving its source this long after the source's effect begins
  /// ([meterSparkLaunch]) and sparks of one move at least [meterSparkGap]
  /// apart; a full meter held before it discharges into the tray in the
  /// same move ([meterFullHold]) and draining ([meterDrain]); the slot's
  /// light burst within the arrival ([arrivalBurst]); the Pristine board
  /// flash ([pristineFlash]). S24b (D058) shortened [recolorShift] 160 →
  /// 120 ms, [prismMorph] 220 → 160 ms, [meterFacetFill] 220 → 140 ms,
  /// [meterFullHold] 280 → 200 ms (it must outlast the fill: the full
  /// meter still shows for 60 ms) and [arrivalBurst] 240 → 160 ms.
  static const Duration recolorShift = Duration(milliseconds: 120);
  static const Duration prismMorph = Duration(milliseconds: 160);
  static const Duration meterFacetFill = Duration(milliseconds: 140);
  static const Duration meterPing = Duration(milliseconds: 360);
  static const Duration meterSparkLaunch = Duration(milliseconds: 120);
  static const Duration meterSparkGap = Duration(milliseconds: 70);
  static const Duration meterFullHold = Duration(milliseconds: 200);
  static const Duration meterDrain = Duration(milliseconds: 200);
  static const Duration arrivalBurst = Duration(milliseconds: 160);
  static const Duration pristineFlash = Duration(milliseconds: 520);

  // ── §4.4 Streak / combo ─────────────────────────────────────────────────
  /// The combo badge appears at this streak with a scale punch.
  static const int comboMinStreak = 2;
  static const double comboPunchFrom = 1.3;
  static const double comboPunchTo = 1;
  static const Duration comboPunch = Duration(milliseconds: 180);

  /// Rim light gold rises from 20% to 100% with streak; ember fire at 4+.
  static const double rimStreakFrom = 0.20;
  static const double rimStreakTo = 1;
  static const int rimFireStreak = 4;

  /// Streak break: the rim cools down.
  static const Duration rimCool = Duration(milliseconds: 600);

  // ── §4.5 Score & feedback text ──────────────────────────────────────────
  /// Score count-up: min(600, 120 + delta / 4) ms, easeOutCubic.
  static const Duration countUpMax = Duration(milliseconds: 600);
  static const Duration countUpBase = Duration(milliseconds: 120);
  static const double countUpPerPoint = 0.25;
  static const Curve countUpCurve = Curves.easeOutCubic;

  /// The count-up duration for a score change of [delta].
  static Duration countUpFor(int delta) => Duration(
    milliseconds: (countUpBase.inMilliseconds + delta * countUpPerPoint)
        .clamp(0, countUpMax.inMilliseconds)
        .floor(),
  );

  /// Floating score text rises and fades.
  static const double floatRise = 60;
  static const Duration floatFade = Duration(milliseconds: 700);

  /// Purity 7 callout: the odd cell flashes before it clears.
  static const Duration oddCellFlash = Duration(milliseconds: 120);

  /// Best-score chase shows within this fraction of the best.
  static const double bestChaseWithin = 0.10;

  /// Danger state pulse cycle.
  static const Duration dangerPulse = Duration(milliseconds: 1200);

  /// §6.4 Results: within this fraction below the best, say how close.
  static const double resultsCloseWithin = 0.15;

  // ── §4.6 Game over ──────────────────────────────────────────────────────
  static const Duration gameOverDesaturate = Duration(milliseconds: 600);
  static const Duration gameOverFallStagger = Duration(milliseconds: 40);

  // ── §4.7 Screen transitions ─────────────────────────────────────────────
  static const Duration prismWipe = Duration(milliseconds: 420);
  static const Duration modal = Duration(milliseconds: 220);
  static const double modalScaleFrom = 0.92;
  static const double modalScaleTo = 1;

  // ── Ambient timings from §3 and §6 ──────────────────────────────────────
  /// §3.4 layer 6: caustic shimmer drift period.
  static const Duration causticPeriod = Duration(seconds: 6);

  /// §3.5 Gem light sweep interval and halo pulse cycle.
  static const Duration gemSweep = Duration(milliseconds: 2400);
  static const Duration gemHaloPulse = Duration(milliseconds: 1600);

  /// §3.7 nebula drift speeds, UV per second.
  static const double nebulaDriftA = 0.01;
  static const double nebulaDriftB = 0.006;

  /// §3.7 lamp haze flicker noise cycle.
  static const Duration lampFlickerCycle = Duration(seconds: 4);

  /// §3.7 the sky tints toward a Prism Clear's color for this long.
  static const Duration skyPrismTint = Duration(milliseconds: 1200);

  /// §6.1 GlassButton press sink.
  static const Duration buttonPress = Duration(milliseconds: 80);

  /// §6.3 Home logo light sweep interval.
  static const Duration logoSweep = Duration(seconds: 5);

  // ── §5 Audio fades (S27, D062; not spec values) ─────────────────────────
  /// Menu ↔ game music crossfade.
  static const Duration musicCrossfade = Duration(milliseconds: 1500);

  /// §4.5 danger state: the game loop crossfades into its low-passed twin
  /// (and back).
  static const Duration musicFilter = Duration(milliseconds: 800);

  /// Ducking (ads), settings changes and returning from the background.
  static const Duration musicDuck = Duration(milliseconds: 300);

  /// The music dips under a big moment (Prism Clear, Gem Burst, …) over
  /// [musicDipAttack] and recovers over [musicDipRecover].
  static const Duration musicDipAttack = Duration(milliseconds: 80);
  static const Duration musicDipRecover = Duration(milliseconds: 1400);
}
