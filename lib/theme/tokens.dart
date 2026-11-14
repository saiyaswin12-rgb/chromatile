import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../core/model/chroma_color.dart';

/// The 4 stops of one chroma color (BUILD_PLAN §3.3).
@immutable
final class ChromaSwatch {
  const ChromaSwatch({
    required this.base,
    required this.light,
    required this.dark,
    required this.glow,
  });

  /// Main body color.
  final Color base;

  /// Highlight.
  final Color light;

  /// Shadow.
  final Color dark;

  /// Emission (inner glow, cast light, halos).
  final Color glow;

  @override
  bool operator ==(Object other) =>
      other is ChromaSwatch &&
      other.base == base &&
      other.light == light &&
      other.dark == dark &&
      other.glow == glow;

  @override
  int get hashCode => Object.hash(base, light, dark, glow);
}

/// Every visual value of BUILD_PLAN §3 and §6 lives here and nowhere else
/// (§0.4 rule 3); `test/spec/spec_conformance_test.dart` checks it against
/// the spec. Timings live in `motion.dart`.
///
/// Sizes marked "× s" are fractions of the cell size `s`; "dp" values are
/// logical pixels. Alphas are 0–1.
abstract final class Tokens {
  // ── §3.2 Surfaces & background ──────────────────────────────────────────
  static const Color bgDeep = Color(0xFF0A0718);
  static const Color bgMid = Color(0xFF1B1240);
  static const Color bgGlow = Color(0xFF3B1E6E);
  static const Color boardSlab = Color(0xFF110C26);
  static const Color boardRim = Color(0xFF2C2258);
  static const Color cellWell = Color(0xFF181236);
  static const Color cellWellEdge = Color(0xFF241B4A);
  static const Color gold = Color(0xFFF5C86B);
  static const Color goldDeep = Color(0xFFB8862E);
  static const Color textHigh = Color(0xFFF4EEFF);
  static const Color textMid = Color(0xFFB9AEDB);
  static const Color textLow = Color(0xFF6E6396);
  static const Color danger = Color(0xFFFF5470);
  static const Color lampWarm = Color(0xFFFFB877);
  static const Color benchWood = Color(0xFF2A1A1C);
  static const Color benchWoodLight = Color(0xFF4A2E2A);

  /// All §3.2 surface tokens by name, in spec order (swatch scene, tests).
  static const Map<String, Color> surfaces = {
    'bgDeep': bgDeep,
    'bgMid': bgMid,
    'bgGlow': bgGlow,
    'boardSlab': boardSlab,
    'boardRim': boardRim,
    'cellWell': cellWell,
    'cellWellEdge': cellWellEdge,
    'gold': gold,
    'goldDeep': goldDeep,
    'textHigh': textHigh,
    'textMid': textMid,
    'textLow': textLow,
    'danger': danger,
    'lampWarm': lampWarm,
    'benchWood': benchWood,
    'benchWoodLight': benchWoodLight,
  };

  // ── §3.3 Chroma palette ─────────────────────────────────────────────────
  static const ChromaSwatch ember = ChromaSwatch(
    base: Color(0xFFFF5A5F),
    light: Color(0xFFFFB3A7),
    dark: Color(0xFFA3123A),
    glow: Color(0xFFFF7A6B),
  );
  static const ChromaSwatch amber = ChromaSwatch(
    base: Color(0xFFFFB23F),
    light: Color(0xFFFFE3A1),
    dark: Color(0xFFB5560F),
    glow: Color(0xFFFFC860),
  );
  static const ChromaSwatch verdant = ChromaSwatch(
    base: Color(0xFF2FE39A),
    light: Color(0xFFB4FFD9),
    dark: Color(0xFF0B7F5A),
    glow: Color(0xFF5CFFB5),
  );
  static const ChromaSwatch tide = ChromaSwatch(
    base: Color(0xFF39B9FF),
    light: Color(0xFFB5E8FF),
    dark: Color(0xFF1745B5),
    glow: Color(0xFF63CCFF),
  );
  static const ChromaSwatch orchid = ChromaSwatch(
    base: Color(0xFFB76BFF),
    light: Color(0xFFE5C7FF),
    dark: Color(0xFF5B1FB0),
    glow: Color(0xFFC98CFF),
  );

  /// The swatch of [color].
  static ChromaSwatch swatch(ChromaColor color) => switch (color) {
    ChromaColor.ember => ember,
    ChromaColor.amber => amber,
    ChromaColor.verdant => verdant,
    ChromaColor.tide => tide,
    ChromaColor.orchid => orchid,
  };

  // ── §3.4 Candied Glass block (fractions × s unless noted) ───────────────
  /// Nominal corner radius.
  static const double cellRadius = 0.22;

  /// Hand-blown variation: each corner radius lies in this range.
  static const double cellRadiusMin = 0.19;
  static const double cellRadiusMax = 0.25;

  /// Gap between cells, dp.
  static const double cellGap = 4;

  /// Layer 0, cast light: `glow` alpha, offset away from the lamp, blur.
  static const double castLightAlpha = 0.16;
  static const Offset castLightOffset = Offset(0.10, 0.14);
  static const double castLightBlur = 0.30;

  /// Atlas sprite padding that holds the cast light.
  static const double atlasPadding = 0.45;

  /// Layer 1, drop shadow (`dark`).
  static const Offset dropShadowOffset = Offset(0, 0.06);
  static const double dropShadowBlur = 0.12;
  static const double dropShadowAlpha = 0.55;

  /// Layer 2, body gradient stops: `light` 0%, `base` 45%, `dark` 100%.
  static const List<double> bodyStops = [0, 0.45, 1];

  /// Layer 3, inner glow: `glow` at this alpha, transparent at this radius.
  static const double innerGlowAlpha = 0.35;
  static const double innerGlowRadius = 0.70;

  /// Layer 4, bevel stroke width and edge alphas.
  static const double bevelWidth = 0.07;
  static const double bevelLightAlpha = 0.70;
  static const double bevelDarkAlpha = 0.80;

  /// Layer 5, specular streak: covers the top 30%, inset, alpha at its
  /// brightest, `lampWarm` tint; variants vary length ±10% and tilt ±4°.
  static const double specularHeight = 0.30;
  static const double specularInset = 0.12;
  static const double specularAlpha = 0.55;
  static const double specularLampTint = 0.20;
  static const double specularLengthJitter = 0.10;
  static const double specularTiltJitterDegrees = 4;

  /// Layer 6, caustic shimmer overlay alpha (its period is in `Motion`).
  static const double causticAlpha = 0.08;

  /// Layer 7, colorblind glyph size and `dark` alpha.
  static const double glyphSize = 0.34;
  static const double glyphAlpha = 0.60;

  /// Hand-blown variants per color.
  static const int blockVariants = 4;

  /// Trapped air bubbles per block, radius range, `light` alpha.
  static const int bubblesMin = 1;
  static const int bubblesMax = 3;
  static const double bubbleRadiusMin = 0.03;
  static const double bubbleRadiusMax = 0.06;
  static const double bubbleAlpha = 0.35;

  /// Internal swirl stroke: `dark` alpha and width.
  static const double swirlAlpha = 0.12;
  static const double swirlWidth = 0.05;

  // ── §3.5 Special cells ──────────────────────────────────────────────────
  /// Gem crystal facets and its halo `glow` alpha range.
  static const int gemFacets = 8;
  static const double gemHaloAlphaMin = 0.25;
  static const double gemHaloAlphaMax = 0.45;

  /// Ice: frosted pale blue.
  static const Color ice = Color(0xFFCFE9FF);
  static const double iceAlpha = 0.55;

  /// Stone: basalt gradient; cracked stone glows `gold` at this alpha.
  static const Color stoneLight = Color(0xFF3A3352);
  static const Color stoneDark = Color(0xFF221C38);
  static const double stoneCrackAlpha = 0.80;

  /// Empty well inner shadow width, px.
  static const double wellInnerShadow = 1;

  // ── §3.6 Board ──────────────────────────────────────────────────────────
  static const double boardRadius = 28;

  /// Top of the slab is this much lighter (vertical sheen).
  static const double boardSheen = 0.06;

  /// Tool-mark scratches (`textHigh` alpha) and the `lampWarm` wash.
  static const double boardScratchAlpha = 0.04;
  static const double boardLampWashAlpha = 0.10;

  /// Rim light stroke width, dp, and its `gold` alpha along the top edge.
  static const double rimWidth = 2;
  static const double rimGoldAlpha = 0.20;

  /// Outer `bgGlow` halo behind the board: size, dp, and alpha.
  static const double boardGlowSize = 40;
  static const double boardGlowAlpha = 0.35;

  /// Placement preview: ghost alpha, outline width, dp, and the luminance
  /// of lines the move would complete.
  static const double ghostAlpha = 0.35;
  static const double ghostOutlineWidth = 1.5;
  static const double previewLineLuminance = 1.20;

  // ── §3.7 Living Sky ─────────────────────────────────────────────────────
  static const double nebulaAlpha = 0.30;
  static const double lampHazeAlpha = 0.12;

  /// Lamp flicker amplitude (± fraction of the haze).
  static const double lampFlicker = 0.015;

  static const int motesMin = 40;
  static const int motesMax = 60;
  static const double moteAlphaMin = 0.10;
  static const double moteAlphaMax = 0.35;
  static const int moteDepths = 3;

  /// Tilt parallax, ± dp.
  static const double moteTilt = 6;

  // ── §3.8 Typography (visual parts) ──────────────────────────────────────
  /// Score fill: `textHigh` → `gold` at this alpha.
  static const double scoreGoldAlpha = 0.30;

  // ── §4 visual magnitudes (timings are in Motion) ────────────────────────
  /// Danger state: empty wells pulse in `danger` at this alpha (§4.5).
  static const double dangerWellAlpha = 0.08;

  /// Modal backdrop blur, sigma (§4.7).
  static const double modalBlur = 12;

  // ── §6 Layout & UI kit ──────────────────────────────────────────────────
  /// Board width = screen width − 2 × this, dp (§6.2).
  static const double boardMargin = 18;
  static const double boardMaxWidth = 520;

  /// Top HUD and tray heights as fractions of the screen height.
  static const double hudHeight = 0.12;
  static const double trayHeight = 0.24;

  /// Tray pieces rest at this scale (§6.2, §4.1).
  static const double trayPieceScale = 0.62;

  /// Score and best-score text sizes, sp.
  static const double scoreSize = 44;
  static const double bestSize = 14;

  /// Workbench ledge brass strip, dp.
  static const double brassStrip = 3;

  /// GlassPanel: radius, dp, backdrop blur sigma, border width, dp.
  static const double panelRadius = 24;
  static const double panelBlur = 20;
  static const double panelBorder = 1;

  /// GlassButton press depth, dp.
  static const double buttonPressDepth = 3;

  /// Home attract-mode board: blur sigma and dim (§6.3).
  static const double attractBlur = 6;
  static const double attractDim = 0.60;
}
