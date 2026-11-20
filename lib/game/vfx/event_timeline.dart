import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;

import '../../core/engine/game_event.dart';
import '../../core/engine/resolution_result.dart';
import '../../core/model/board_state.dart';
import '../../core/model/cell.dart';
import '../../core/model/chroma_color.dart';
import '../../services/haptics_service.dart';
import '../../theme/motion.dart';
import '../../theme/skins/block_skin.dart';
import 'beams.dart';

/// A placed cell's squash (§4.1): 1.0 → 0.88 → 1.06 → 1.0 from [start].
@immutable
final class SquashCue {
  const SquashCue(this.row, this.col, this.start);
  final int row;
  final int col;
  final Duration start;
}

/// A cell leaving the board (§4.2): flash, then scale, rotate and fade,
/// emitting shards and sparks at [start]. [color] is null for cells that
/// had no chroma color (ice, stone).
@immutable
final class ClearCue {
  const ClearCue(
    this.cell,
    this.start,
    this.color, {
    this.wave = 0,
    this.rainbow = false,
    this.gemId,
  });
  final ClearedCell cell;
  final Duration start;
  final ChromaColor? color;

  /// 0 = a line clear; k ≥ 1 = cleared by the k-th Gem Burst wave.
  final int wave;

  /// A cell of bursting gem [gemId]: it is drawn as part of the crystal
  /// (its [BurstCue]) until that gem bursts, then leaves as shards only.
  final int? gemId;

  /// The cell is in a Prism line: it shatters into rainbow shards (§4.3).
  final bool rainbow;
}

/// A freeze-frame (§4.3) of [length] of real time at game time [start]:
/// the timelines stop there and resume after it (`Hitstop`).
@immutable
final class HitstopCue {
  const HitstopCue(this.start, this.length);
  final Duration start;
  final Duration length;
}

/// A Gem Fusion (§4.3) starting at [start]: the 4 blocks of [color] slide
/// toward the 2×2 center over `Motion.fusionSlide`, then a white flash,
/// the crystal pops 0.8 → 1.08 → 1.0 (`Motion.fusionPop`, `elasticOut`)
/// and a `glow` ring shockwave spreads. [variants] are the 4 blocks' skin
/// variants in [Fused.cells] order. When the same move clears the new gem
/// ([cleared]), its cells are drawn by their clear cues and only the flash
/// and the ring play.
@immutable
final class FusionCue {
  const FusionCue({
    required this.gemId,
    required this.row,
    required this.col,
    required this.color,
    required this.start,
    required this.variants,
    this.cleared = false,
  });
  final int gemId;
  final int row;
  final int col;
  final ChromaColor color;
  final Duration start;
  final List<int> variants;
  final bool cleared;

  /// The 4 cells, row-major (as [Fused.cells]).
  List<(int, int)> get cells => [
    (row, col),
    (row, col + 1),
    (row + 1, col),
    (row + 1, col + 1),
  ];

  /// When the slide ends: the flash, the crystal pop and the ring start.
  Duration get popStart => start + Motion.fusionSlide;

  /// When everything of the fusion is over.
  Duration get end =>
      popStart +
      [
        Motion.fusionPop,
        Motion.fusionFlash,
        Motion.fusionRing,
      ].reduce((a, b) => a > b ? a : b);
}

/// The sky tints toward [color] for `Motion.skyPrismTint` from [start]
/// (§3.7, a Prism Clear).
@immutable
final class SkyTintCue {
  const SkyTintCue(this.start, this.color);
  final Duration start;
  final ChromaColor color;
}

/// A Gem Burst (§4.3) of gem [gemId] (top-left [row], [col]) in chain
/// wave [depth] (1 = first), at game time [start]: the wave's hitstop
/// (`Motion.burstHitstopFor`) freezes the frame first, then the crystal
/// swells and shatters (`Motion.burstPop`), 4 beams fire along its 2 rows
/// and 2 columns (`Motion.burstBeams`), a ripple spreads from its center
/// (`Motion.burstRipple`) and the colors split (`Motion.burstAberration`).
/// The player draws the crystal from [shownFrom] (the landing: the
/// board's after-state no longer has it) until it bursts; a gem fused by
/// the same move pops in at [formsAt] first.
@immutable
final class BurstCue {
  const BurstCue({
    required this.gemId,
    required this.row,
    required this.col,
    required this.color,
    required this.depth,
    required this.start,
    required this.shownFrom,
    this.formsAt,
  });
  final int gemId;
  final int row;
  final int col;
  final ChromaColor color;
  final int depth;
  final Duration start;
  final Duration shownFrom;
  final Duration? formsAt;

  /// The freeze before this wave (90 ms + 30 ms per extra depth, ≤ 180).
  Duration get hitstop => Motion.burstHitstopFor(depth);

  /// The `burst` sfx pitch for this wave: +2 semitones per wave after the
  /// first (§4.3; S27 plays it).
  int get pitchSemitones => Motion.chainPitchSemitones * (depth - 1);

  /// When everything of this burst is over (the ripple lasts longest).
  Duration get end =>
      start +
      [
        Motion.burstRipple,
        Motion.burstBeams,
        Motion.burstPop,
        Motion.burstAberrationDecay,
      ].reduce((a, b) => a > b ? a : b);
}

/// "PRISM ×[factor]" (§4.3) in [color] with a gold outline, above the
/// score text at the drop center ([row], [col]).
@immutable
final class PrismTextCue {
  const PrismTextCue({
    required this.start,
    required this.row,
    required this.col,
    required this.color,
    required this.factor,
  });
  final Duration start;
  final int row;
  final int col;
  final ChromaColor color;
  final double factor;

  /// The lettering: "PRISM ×4".
  String get label {
    final f = factor == factor.roundToDouble()
        ? factor.toInt().toString()
        : factor.toString();
    return 'PRISM ×$f';
  }
}

/// A line beam (§4.2) sweeping outward from the drop center along [line];
/// for a Prism line, the spectral beam of §4.3 (`Motion.prismBeam`).
@immutable
final class BeamCue {
  const BeamCue(this.line, this.start, this.from);
  final ClearedLine line;
  final Duration start;

  /// The index along the line the sweep starts from (the drop center).
  final int from;

  /// The sweep's length: the spectral beam for a Prism line.
  Duration get sweep => line.isPrism ? Motion.prismBeam : Motion.lineBeam;
}

/// A screen shake of [amplitude] px from [start], decaying (§4.2).
@immutable
final class ShakeCue {
  const ShakeCue(this.start, this.amplitude);
  final Duration start;
  final double amplitude;
}

@immutable
final class HapticCue {
  const HapticCue(this.start, this.kind);
  final Duration start;
  final HapticKind kind;
}

/// The size class of a floating score text (§4.5: "bigger events use
/// bigger text, 3 sizes").
enum ScoreTextSize { small, medium, large }

/// A purity callout tag beside the score text (§4.5): a cleared line of
/// purity 6 or 7, shown as "6/8" / "7/8" in its dominant color.
@immutable
final class PurityTag {
  const PurityTag(this.purity, this.color);
  final int purity;
  final ChromaColor? color;
}

/// Floating score text (§4.5): "+[points]" rising 60 px and fading over
/// 700 ms from the drop center ([row], [col]) in the clear's dominant
/// [color] (null: `textHigh`), with the purity [tags].
@immutable
final class ScoreTextCue {
  const ScoreTextCue({
    required this.points,
    required this.start,
    required this.row,
    required this.col,
    required this.color,
    required this.size,
    this.tags = const [],
  });
  final int points;
  final Duration start;
  final int row;
  final int col;
  final ChromaColor? color;
  final ScoreTextSize size;
  final List<PurityTag> tags;
}

/// The one odd cell of a purity-7 line flashing `textHigh` for
/// `Motion.oddCellFlash` before it clears (§4.5).
@immutable
final class OddCellCue {
  const OddCellCue(this.row, this.col, this.start);
  final int row;
  final int col;
  final Duration start;
}

/// The run passed its best score (§4.5): a confetti glass burst and
/// "NEW BEST", once per run.
@immutable
final class NewBestCue {
  const NewBestCue(this.start);
  final Duration start;

  /// How long the "NEW BEST" lettering stays (not a spec value, D047).
  static const Duration length = Duration(milliseconds: 1500);
}

/// A dealt piece popping into tray slot [slot] (§4.1).
@immutable
final class DealCue {
  const DealCue(this.slot, this.start);
  final int slot;
  final Duration start;
}

/// Everything one move shows, on one clock whose zero is the moment the
/// move was committed (the drop): BUILD_PLAN §4.1, §4.2, §4.8, §8.4.
///
/// Order: the piece lands (`Motion.drop`, 120 ms); at landing the placed
/// cells squash with a `Motion.squashStagger` ripple outward from the drop
/// center, the place haptic fires, and cleared cells start leaving at
/// `Motion.clearStagger` per cell of distance from that center (Chebyshev
/// distance, D046), with the line beams, the shake and the clear haptic;
/// Gem Burst waves follow at `Motion.chainWaveDelay` each, each frozen by
/// its hitstop first; newly dealt
/// pieces pop in from landing at `Motion.dealStagger` per slot.
@immutable
final class EventTimeline {
  const EventTimeline({
    this.squashes = const [],
    this.clears = const [],
    this.beams = const [],
    this.shakes = const [],
    this.haptics = const [],
    this.deals = const [],
    this.texts = const [],
    this.oddCells = const [],
    this.newBest = const [],
    this.hitstops = const [],
    this.fusions = const [],
    this.bursts = const [],
    this.skyTints = const [],
    this.prismTexts = const [],
    this.lockUntil = Duration.zero,
    this.end = Duration.zero,
  });

  /// The timeline of [result] (an accepted move). [before] (the board the
  /// move was played on) gives the fused blocks their skin variants;
  /// [prismFactor] is the purity factor the "PRISM ×4" text shows.
  factory EventTimeline.build(
    ResolutionResult result, {
    BoardState? before,
    double prismFactor = 4,
  }) {
    final placed = result.eventsOf<Placed>();
    if (placed.isEmpty) return const EventTimeline();
    final p = placed.single;
    final center = centerCell(p.cells);
    const land = Motion.drop;
    int dist(int r, int c) =>
        math.max((r - center.$1).abs(), (c - center.$2).abs());
    Duration after(Duration base, Duration step, int n) => base + step * n;

    final cleared = <(int, int)>{};
    final clears = <ClearCue>[];
    final beams = <BeamCue>[];
    final oddCells = <OddCellCue>[];
    for (final e in result.eventsOf<LinesCleared>()) {
      // §4.5: in a purity-7 line the one cell off the dominant color
      // flashes first and clears only after its flash.
      final odd = <(int, int)>{};
      for (final line in e.lines.where((l) => l.purity == 7)) {
        final cells = line.cells.toSet();
        for (final c in e.cells) {
          if (cells.contains((c.row, c.col)) &&
              c.before.color != line.dominantColor &&
              odd.add((c.row, c.col))) {
            oddCells.add(OddCellCue(c.row, c.col, land));
          }
        }
      }
      final prismCells = {
        for (final line in e.lines.where((l) => l.isPrism)) ...line.cells,
      };
      for (final c in e.cells) {
        cleared.add((c.row, c.col));
        var start = after(land, Motion.clearStagger, dist(c.row, c.col));
        if (odd.contains((c.row, c.col)) &&
            start < land + Motion.oddCellFlash) {
          start = land + Motion.oddCellFlash;
        }
        clears.add(
          ClearCue(
            c,
            start,
            c.before.color,
            rainbow: prismCells.contains((c.row, c.col)),
          ),
        );
      }
      for (final line in e.lines) {
        beams.add(
          BeamCue(
            line,
            land,
            line.axis == LineAxis.row ? center.$2 : center.$1,
          ),
        );
      }
    }
    // §4.3 Gem Burst: wave k starts k × chainWaveDelay after the line
    // clear's last cell starts (D046) and is frozen by its hitstop first;
    // its cells leave staggered outward from the gem's 2×2, behind the
    // beams (D051).
    final lineEnd = clears.isEmpty
        ? land
        : clears.map((c) => c.start).reduce((a, b) => a > b ? a : b);
    final haptics = <HapticCue>[HapticCue(land, HapticKind.light)];
    final hitstops = <HitstopCue>[];
    final fusedAt = {
      for (final f in result.eventsOf<Fused>())
        f.gemId: land + Motion.fusionSlide,
    };
    final bursts = <BurstCue>[];
    for (final b in result.eventsOf<GemBurst>()) {
      final waveStart = lineEnd + Motion.chainWaveDelay * b.depth;
      final cue = BurstCue(
        gemId: b.gemId,
        row: b.row,
        col: b.col,
        color: b.color,
        depth: b.depth,
        start: waveStart,
        shownFrom: fusedAt[b.gemId] ?? land,
        formsAt: fusedAt[b.gemId],
      );
      bursts.add(cue);
      // One freeze and one heavy haptic per wave (§4.3, §4.8).
      if (!hitstops.any((h) => h.start == waveStart)) {
        hitstops.add(HitstopCue(waveStart, cue.hitstop));
        haptics.add(HapticCue(waveStart, HapticKind.heavy));
      }
      for (final c in b.cells) {
        cleared.add((c.row, c.col));
        final d = math.max(
          math.max(0, math.max(b.row - c.row, c.row - b.row - 1)),
          math.max(0, math.max(b.col - c.col, c.col - b.col - 1)),
        );
        clears.add(
          ClearCue(
            c,
            after(waveStart, Motion.clearStagger, d),
            c.before.color ?? b.color,
            wave: b.depth,
          ),
        );
      }
    }
    // A bursting gem's cells are its crystal until it bursts.
    final burstOf = {for (final b in bursts) b.gemId: b};
    for (final (i, c) in clears.indexed) {
      final before = c.cell.before;
      final b = before.kind == CellKind.gem ? burstOf[before.gemId] : null;
      if (b == null) continue;
      clears[i] = ClearCue(
        c.cell,
        b.start,
        c.color,
        wave: b.depth,
        rainbow: c.rainbow,
        gemId: b.gemId,
      );
    }
    final lines = result.linesCleared;
    final shakes = <ShakeCue>[
      if (Motion.shakeFor(lines) > 0) ShakeCue(land, Motion.shakeFor(lines)),
    ];
    // §4.3 Prism Clear: a freeze-frame as the piece lands, then the
    // spectral beam (the line's BeamCue), rainbow shards, the sky tint and
    // "PRISM ×4"; §4.8: a heavy haptic instead of the medium clear one.
    final prismLines = result.lines.where((l) => l.isPrism).toList();
    if (prismLines.isNotEmpty) {
      hitstops.insert(0, const HitstopCue(land, Motion.prismHitstop));
    }
    final skyTints = <SkyTintCue>[
      if (prismLines.isNotEmpty)
        SkyTintCue(land, prismLines.first.dominantColor!),
    ];
    if (prismLines.isNotEmpty) {
      haptics.add(HapticCue(land, HapticKind.heavy));
    } else if (lines > 0) {
      haptics.add(HapticCue(land, HapticKind.medium));
    }

    // §4.3 Gem Fusion: from landing; a gem the same move clears keeps
    // only its flash and ring (its cells leave with the clear).
    final fusions = <FusionCue>[];
    for (final f in result.eventsOf<Fused>()) {
      int variant((int, int) rc) {
        final (r, c) = rc;
        final id = p.cells.contains(rc)
            ? p.placementId
            : before?.cellAt(r, c).placementId ?? 0;
        return BlockSkin.variantFor(r, c, id);
      }

      fusions.add(
        FusionCue(
          gemId: f.gemId,
          row: f.row,
          col: f.col,
          color: f.color,
          start: land,
          variants: [for (final rc in f.cells) variant(rc)],
          cleared: f.cells.any(cleared.contains),
        ),
      );
      final pop = land + Motion.fusionSlide;
      if (!haptics.any((h) => h.start == pop)) {
        haptics.add(HapticCue(pop, HapticKind.medium));
      }
    }

    final squashes = [
      for (final (r, c) in p.cells)
        if (!cleared.contains((r, c)))
          SquashCue(r, c, after(land, Motion.squashStagger, dist(r, c))),
    ];

    final deals = <DealCue>[
      for (final e in result.eventsOf<Dealt>())
        for (var i = 0; i < e.pieces.length; i++)
          DealCue(i, land + Motion.dealStagger * i),
    ];

    final texts = <ScoreTextCue>[
      if (clears.isNotEmpty && result.points > 0)
        ScoreTextCue(
          points: result.points,
          start: land,
          row: center.$1,
          col: center.$2,
          color: dominantOf(result.lines),
          size: sizeFor(result),
          tags: [
            for (final l
                in result.lines.toList()
                  ..sort((a, b) => b.purity.compareTo(a.purity)))
              if (l.purity == 6 || l.purity == 7)
                PurityTag(l.purity, l.dominantColor),
          ],
        ),
    ];
    // One "PRISM ×4" per move, in the first Prism line's color (D050).
    final prismTexts = <PrismTextCue>[
      if (prismLines.isNotEmpty)
        PrismTextCue(
          start: land,
          row: center.$1,
          col: center.$2,
          color: prismLines.first.dominantColor!,
          factor: prismFactor,
        ),
    ];

    // §8.4: input (dropping) is locked only during hitstop and clear
    // animations of 200 ms or more (pickup stays free).
    final clearEnd = clears.isEmpty
        ? Duration.zero
        : clears
              .map((c) => c.start + Motion.clearFlash + Motion.clearFade)
              .reduce((a, b) => a > b ? a : b);
    final clearLength = clearEnd - land;
    final lockUntil = clearLength >= const Duration(milliseconds: 200)
        ? clearEnd
        : Duration.zero;

    var end = land;
    void extend(Duration d) {
      if (d > end) end = d;
    }

    for (final s in squashes) {
      extend(s.start + Motion.squash);
    }
    if (clears.isNotEmpty) extend(clearEnd + Motion.shardLifeMax);
    for (final b in beams) {
      extend(
        b.start +
            b.sweep +
            (b.line.isPrism ? Motion.prismBeamFade : LineBeam.fadeOut),
      );
    }
    for (final f in fusions) {
      extend(f.end);
    }
    for (final b in bursts) {
      extend(b.end);
    }
    for (final s in skyTints) {
      extend(s.start + Motion.skyPrismTint);
    }
    for (final t in prismTexts) {
      extend(t.start + Motion.prismText);
    }
    for (final s in shakes) {
      extend(s.start + Motion.shakeDecay);
    }
    for (final d in deals) {
      extend(d.start + Motion.dealPop);
    }
    for (final t in texts) {
      extend(t.start + Motion.floatFade);
    }

    return EventTimeline(
      squashes: squashes,
      clears: clears,
      beams: beams,
      shakes: shakes,
      haptics: haptics..sort((a, b) => a.start.compareTo(b.start)),
      deals: deals,
      texts: texts,
      oddCells: oddCells,
      hitstops: hitstops..sort((a, b) => a.start.compareTo(b.start)),
      fusions: fusions,
      bursts: bursts,
      skyTints: skyTints,
      prismTexts: prismTexts,
      lockUntil: lockUntil,
      end: end,
    );
  }

  /// The pop-in of a fresh tray (game start, restart): from 0.
  factory EventTimeline.deal(int pieces) {
    final deals = [
      for (var i = 0; i < pieces; i++) DealCue(i, Motion.dealStagger * i),
    ];
    return EventTimeline(
      deals: deals,
      end: deals.isEmpty ? Duration.zero : deals.last.start + Motion.dealPop,
    );
  }

  /// The run passing its best score at [start] (§4.5).
  factory EventTimeline.newBest({Duration start = Motion.drop}) =>
      EventTimeline(
        newBest: [NewBestCue(start)],
        end: start + NewBestCue.length,
      );

  /// The clear's dominant color: the lines' dominant colors weighted by
  /// purity (ties: enum order); null when no line has one.
  static ChromaColor? dominantOf(List<ClearedLine> lines) {
    final weight = <ChromaColor, int>{};
    for (final l in lines) {
      final c = l.dominantColor;
      if (c != null) weight[c] = (weight[c] ?? 0) + l.purity;
    }
    ChromaColor? best;
    for (final c in ChromaColor.values) {
      final w = weight[c] ?? 0;
      if (w > 0 && (best == null || w > weight[best]!)) best = c;
    }
    return best;
  }

  /// §4.5 three sizes: large for a Prism line, a Gem Burst or 3+ lines;
  /// medium for 2 lines; small otherwise (the thresholds are D047).
  static ScoreTextSize sizeFor(ResolutionResult result) {
    final lines = result.linesCleared;
    if (result.prismLines > 0 || result.gemsBurst > 0 || lines >= 3) {
      return ScoreTextSize.large;
    }
    return lines == 2 ? ScoreTextSize.medium : ScoreTextSize.small;
  }

  /// The placed cell nearest the placement's mean (ties: first in order):
  /// the "drop center" the ripples spread from.
  static (int, int) centerCell(List<(int, int)> cells) {
    final mr = cells.map((c) => c.$1).reduce((a, b) => a + b) / cells.length;
    final mc = cells.map((c) => c.$2).reduce((a, b) => a + b) / cells.length;
    var best = cells.first;
    var bestD = double.infinity;
    for (final c in cells) {
      final d = math.pow(c.$1 - mr, 2) + math.pow(c.$2 - mc, 2).toDouble();
      if (d < bestD - 1e-9) {
        best = c;
        bestD = d.toDouble();
      }
    }
    return best;
  }

  final List<SquashCue> squashes;
  final List<ClearCue> clears;
  final List<BeamCue> beams;
  final List<ShakeCue> shakes;
  final List<HapticCue> haptics;
  final List<DealCue> deals;
  final List<ScoreTextCue> texts;
  final List<OddCellCue> oddCells;
  final List<NewBestCue> newBest;

  /// Freeze-frames, in start order.
  final List<HitstopCue> hitstops;
  final List<FusionCue> fusions;

  /// Gem Bursts in burst order (waves ascending).
  final List<BurstCue> bursts;
  final List<SkyTintCue> skyTints;
  final List<PrismTextCue> prismTexts;

  /// Drops are held until this time (zero: never locked). A running
  /// hitstop locks them too (`EventPlayer.isLocked`).
  final Duration lockUntil;

  /// When everything (including the last shard) is over.
  final Duration end;
}
