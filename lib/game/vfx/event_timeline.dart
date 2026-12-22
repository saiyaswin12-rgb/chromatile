import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;

import '../../core/engine/game_event.dart';
import '../../core/engine/resolution_result.dart';
import '../../core/model/board_state.dart';
import '../../core/model/cell.dart';
import '../../core/model/chroma_color.dart';
import '../../services/audio_service.dart';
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

/// "CHAIN ×[depth]" (S24b, D058: at GATE-S24 the Gem Burst was "good, but
/// needs to be more interesting") for chain wave [depth] ≥ 2: from the
/// wave's start (its freeze) until [until] (the next wave's callout, or
/// `Motion.chainText` later), above the wave's first gem (top-left [row],
/// [col]) in its [color].
@immutable
final class ChainTextCue {
  const ChainTextCue({
    required this.depth,
    required this.start,
    required this.until,
    required this.row,
    required this.col,
    required this.color,
  });
  final int depth;
  final Duration start;
  final Duration until;
  final int row;
  final int col;
  final ChromaColor color;

  /// The lettering: "CHAIN ×2".
  String get label => 'CHAIN ×$depth';

  /// The callout is replaced by the next wave's before its own end.
  bool get cut => until < start + Motion.chainText;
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

/// A sound at [start] (§5, P5.3; the mapping is [SoundMap]).
@immutable
final class SoundCue {
  const SoundCue(this.start, this.call);
  final Duration start;
  final SfxCall call;

  @override
  String toString() => 'SoundCue(${start.inMilliseconds} ms, $call)';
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

/// A block of the Prism recolor wave: column [col] of the row, shifting
/// from [from] (its skin [variant]) to the wave's color.
@immutable
final class RecolorCell {
  const RecolorCell(this.col, this.from, this.variant);
  final int col;
  final ChromaColor from;
  final int variant;
}

/// A Prism Piece placed at ([row], [col]) took [color] (§2.6). From
/// [start] (the landing) its crystal melts into a block of [color]
/// (`Motion.prismMorph`) and a wave of light runs outward along the row at
/// `Motion.recolorStagger` per cell; each block in [cells] shifts hue as
/// the wave reaches it (`Motion.recolorShift`). Fusions and clears wait
/// for [end] (SESSIONS S21 step 4).
@immutable
final class RecolorCue {
  const RecolorCue({
    required this.row,
    required this.col,
    required this.color,
    required this.start,
    this.cells = const [],
  });
  final int row;
  final int col;
  final ChromaColor color;
  final Duration start;
  final List<RecolorCell> cells;

  /// When the wave reaches column [c].
  Duration startFor(int c) => start + Motion.recolorStagger * (c - col).abs();

  /// When the last recolored block has shifted (at least one shift after
  /// the landing, so the melt reads first).
  Duration get end {
    var last = start + Motion.recolorShift;
    for (final c in cells) {
      final e = startFor(c.col) + Motion.recolorShift;
      if (e > last) last = e;
    }
    return last;
  }
}

/// A Prism Meter charge spark (§4.3): it leaves [source] (board cell
/// coordinates: cell (r, c)'s center is (r, c)) at [start] and flies to
/// facet [facet] (0 = left) along a bezier curve over `Motion.meterSpark`;
/// the facet lights with a ping when it arrives. [color] tints it (null:
/// spectral).
@immutable
final class SparkCue {
  const SparkCue({
    required this.source,
    required this.start,
    required this.facet,
    this.color,
  });
  final (double, double) source;
  final Duration start;
  final int facet;
  final ChromaColor? color;

  Duration get arrive => start + Motion.meterSpark;
}

/// The Prism Meter in one move (§2.4 step 10, §4.3): [facetsBefore] lit
/// facets (3 while a Prism Piece is pending), one [sparks] per charge
/// source lighting the next facet, and [facetsAfter] once the move is
/// over. When the move deals the Prism Piece, the meter discharges at
/// [discharge]: its facets drain while a spark carries the light down to
/// the tray slot, where the arrival (an [ArrivalCue]) begins.
@immutable
final class MeterCue {
  const MeterCue({
    required this.facetsBefore,
    required this.facetsAfter,
    this.sparks = const [],
    this.filled = false,
    this.discharge,
    this.dischargeSlot,
  });
  final int facetsBefore;
  final int facetsAfter;
  final List<SparkCue> sparks;

  /// The meter reached 3 this move.
  final bool filled;
  final Duration? discharge;
  final int? dischargeSlot;

  /// When the meter shows full (the last spark arrived); null unless
  /// [filled].
  Duration? get fullAt => !filled
      ? null
      : sparks.isEmpty
      ? Duration.zero
      : sparks.map((s) => s.arrive).reduce((a, b) => a > b ? a : b);

  /// When the meter's part of the move is over.
  Duration get end {
    var e = Duration.zero;
    for (final s in sparks) {
      final a = s.arrive + Motion.meterPing;
      if (a > e) e = a;
    }
    final d = discharge;
    if (d != null && d + Motion.meterSpark > e) e = d + Motion.meterSpark;
    return e;
  }
}

/// The Prism Piece arriving in tray slot [slot] (§4.3): the slot opens
/// with a light burst and the piece descends rotating, trailing rainbow
/// dust, over `Motion.prismArrival` from [start].
@immutable
final class ArrivalCue {
  const ArrivalCue(this.slot, this.start);
  final int slot;
  final Duration start;

  Duration get end => start + Motion.prismArrival;
}

/// Pristine (§2.5, §4.3): the board is empty after the move. From
/// [start] the board flashes gold, a slow shockwave spreads and
/// "PRISTINE" is lettered in gold glass over `Motion.pristine`.
@immutable
final class PristineCue {
  const PristineCue(this.start);
  final Duration start;

  Duration get end => start + Motion.pristine;
}

/// The streak changes (§2.7, §4.4) at [start]: the move's resolution
/// (a clear raises it as the lines go; a second miss breaks it as the
/// piece lands). Only real changes get a cue (a first miss shows nothing).
@immutable
final class StreakCue {
  const StreakCue({required this.start, required this.from, required this.to});
  final Duration start;
  final int from;
  final int to;

  /// An active streak was lost: the rim cools, the badge breaks.
  bool get broken => from > 0 && to == 0;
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
    this.sounds = const [],
    this.deals = const [],
    this.texts = const [],
    this.oddCells = const [],
    this.newBest = const [],
    this.hitstops = const [],
    this.fusions = const [],
    this.bursts = const [],
    this.skyTints = const [],
    this.prismTexts = const [],
    this.chainTexts = const [],
    this.recolor,
    this.meter,
    this.arrivals = const [],
    this.pristines = const [],
    this.streak,
    this.resolveStart = Motion.drop,
    this.lockUntil = Duration.zero,
    this.clearEnd = Duration.zero,
    this.end = Duration.zero,
  });

  /// The timeline of [result] (an accepted move). [before] (the board the
  /// move was played on) gives the fused blocks their skin variants and
  /// the recolored blocks their old colors; [prismFactor] is the purity
  /// factor the "PRISM ×4" text shows; [meterBefore] and [pendingBefore]
  /// are the Prism Meter and `prismPending` the move started from;
  /// [bigClearLines] is the clear size that charges the meter (§2.4 step
  /// 10, `GameConfig.bigClearLines`).
  factory EventTimeline.build(
    ResolutionResult result, {
    BoardState? before,
    double prismFactor = 4,
    int meterBefore = 0,
    bool pendingBefore = false,
    int bigClearLines = 3,
  }) {
    final placed = result.eventsOf<Placed>();
    if (placed.isEmpty) return const EventTimeline();
    final p = placed.single;
    final center = centerCell(p.cells);
    const land = Motion.drop;
    int dist(int r, int c) =>
        math.max((r - center.$1).abs(), (c - center.$2).abs());
    Duration after(Duration base, Duration step, int n) => base + step * n;

    // S21: a Prism Piece's recolor wave plays first; everything the move
    // resolves (fusions, clears, bursts, texts) starts when it is over.
    RecolorCue? recolor;
    final recolored = result.eventsOf<Recolored>();
    if (p.piece.isPrism && recolored.isNotEmpty) {
      final e = recolored.single;
      final (row, col) = p.cells.single;
      recolor = RecolorCue(
        row: row,
        col: col,
        color: e.color,
        start: land,
        cells: [
          for (final (r, c) in e.cells)
            if (before?.cellAt(r, c) case final old?
                when old.color != null && old.color != e.color)
              RecolorCell(
                c,
                old.color!,
                BlockSkin.variantFor(r, c, old.placementId ?? 0),
              ),
        ],
      );
    }
    final resolve = recolor?.end ?? land;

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
            oddCells.add(OddCellCue(c.row, c.col, resolve));
          }
        }
      }
      final prismCells = {
        for (final line in e.lines.where((l) => l.isPrism)) ...line.cells,
      };
      for (final c in e.cells) {
        cleared.add((c.row, c.col));
        var start = after(resolve, Motion.clearStagger, dist(c.row, c.col));
        if (odd.contains((c.row, c.col)) &&
            start < resolve + Motion.oddCellFlash) {
          start = resolve + Motion.oddCellFlash;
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
            resolve,
            line.axis == LineAxis.row ? center.$2 : center.$1,
          ),
        );
      }
    }
    // §4.3 Gem Burst: wave k starts k × chainWaveDelay after the line
    // clear's sweep has reached every first-wave gem (S24b, D058; D046 and
    // D051 waited for the sweep's last cell) and is frozen by its hitstop
    // first; its cells leave staggered outward from the gem's 2×2 at
    // `Motion.burstClearStagger`, behind the beams (D051).
    // A gem fused by this move pops in here, and never bursts before.
    final fusedAt = {
      for (final f in result.eventsOf<Fused>())
        f.gemId: resolve + Motion.fusionSlide,
    };
    final lineStart = {
      for (final c in clears) (c.cell.row, c.cell.col): c.start,
    };
    var trigger = resolve;
    for (final b in result.eventsOf<GemBurst>().where((b) => b.depth == 1)) {
      Duration? hit;
      for (final rc in [
        (b.row, b.col),
        (b.row, b.col + 1),
        (b.row + 1, b.col),
        (b.row + 1, b.col + 1),
      ]) {
        final s = lineStart[rc];
        if (s != null && (hit == null || s < hit)) hit = s;
      }
      final formed = fusedAt[b.gemId];
      if (formed != null && (hit == null || formed > hit)) hit = formed;
      if (hit != null && hit > trigger) trigger = hit;
    }
    final haptics = <HapticCue>[HapticCue(land, HapticKind.light)];
    final hitstops = <HitstopCue>[];
    final bursts = <BurstCue>[];
    for (final b in result.eventsOf<GemBurst>()) {
      final waveStart = trigger + Motion.chainWaveDelay * b.depth;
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
            after(waveStart, Motion.burstClearStagger, d),
            c.before.color ?? b.color,
            wave: b.depth,
          ),
        );
      }
    }
    // S24b (D058): a "CHAIN ×N" callout from the 2nd wave on, above the
    // wave's first gem (engine order); each wave's callout replaces the
    // previous one.
    final waveFirst = <int, BurstCue>{};
    for (final b in bursts) {
      waveFirst.putIfAbsent(b.depth, () => b);
    }
    final chainDepths = waveFirst.keys.where((d) => d >= 2).toList()..sort();
    final chainTexts = <ChainTextCue>[
      for (final (i, d) in chainDepths.indexed)
        ChainTextCue(
          depth: d,
          start: waveFirst[d]!.start,
          until: i + 1 < chainDepths.length
              ? waveFirst[chainDepths[i + 1]]!.start
              : waveFirst[d]!.start + Motion.chainText,
          row: waveFirst[d]!.row,
          col: waveFirst[d]!.col,
          color: waveFirst[d]!.color,
        ),
    ];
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
      if (Motion.shakeFor(lines) > 0) ShakeCue(resolve, Motion.shakeFor(lines)),
    ];
    // §4.3 Prism Clear: a freeze-frame as the line resolves, then the
    // spectral beam (the line's BeamCue), rainbow shards, the sky tint and
    // "PRISM ×4"; §4.8: a heavy haptic instead of the medium clear one.
    final prismLines = result.lines.where((l) => l.isPrism).toList();
    if (prismLines.isNotEmpty) {
      hitstops.insert(0, HitstopCue(resolve, Motion.prismHitstop));
    }
    final skyTints = <SkyTintCue>[
      if (prismLines.isNotEmpty)
        SkyTintCue(resolve, prismLines.first.dominantColor!),
    ];
    if (prismLines.isNotEmpty) {
      haptics.add(HapticCue(resolve, HapticKind.heavy));
    } else if (lines > 0) {
      haptics.add(HapticCue(resolve, HapticKind.medium));
    }

    // §4.3 Gem Fusion: as the move resolves; a gem the same move clears keeps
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
          start: resolve,
          variants: [for (final rc in f.cells) variant(rc)],
          cleared: f.cells.any(cleared.contains),
        ),
      );
      final pop = resolve + Motion.fusionSlide;
      if (!haptics.any((h) => h.start == pop)) {
        haptics.add(HapticCue(pop, HapticKind.medium));
      }
    }

    final squashes = [
      for (final (r, c) in p.cells)
        if (!cleared.contains((r, c)))
          SquashCue(r, c, after(land, Motion.squashStagger, dist(r, c))),
    ];

    // The Prism Piece doesn't pop in: it arrives from the meter (below).
    final dealt = result.eventsOf<Dealt>();
    final prismSlot = dealt.isEmpty
        ? null
        : dealt.single.pieces.indexWhere((piece) => piece.isPrism);
    final deals = <DealCue>[
      for (final e in dealt)
        for (var i = 0; i < e.pieces.length; i++)
          if (!e.pieces[i].isPrism) DealCue(i, land + Motion.dealStagger * i),
    ];

    // §4.3 Prism Meter charge: one spark per source (each Prism line, the
    // first burst Gem, the center of a 3+-line clear), each lighting the
    // next facet; a meter that fills holds full, and when this move deals
    // the Prism Piece the meter discharges into its tray slot (S21).
    final meterEvent = result.eventsOf<MeterChanged>().firstOrNull;
    final dischargeSlot = prismSlot == null || prismSlot < 0 ? null : prismSlot;
    MeterCue? meter;
    final arrivals = <ArrivalCue>[];
    if (meterEvent != null || dischargeSlot != null) {
      int facets(int m, bool pending) => pending ? 3 : math.min(m, 3);
      final facetsBefore = facets(meterBefore, pendingBefore);
      final sources = <((double, double), Duration, ChromaColor?)>[
        for (final l in prismLines)
          (
            l.axis == LineAxis.row
                ? (l.index.toDouble(), 3.5)
                : (3.5, l.index.toDouble()),
            resolve + Motion.meterSparkLaunch,
            l.dominantColor,
          ),
        if (bursts.isNotEmpty)
          (
            (bursts.first.row + 0.5, bursts.first.col + 0.5),
            bursts.first.start + Motion.meterSparkLaunch,
            bursts.first.color,
          ),
        if (lines >= bigClearLines)
          (
            (
              result.lines
                      .map(
                        (l) =>
                            l.axis == LineAxis.row ? l.index.toDouble() : 3.5,
                      )
                      .reduce((a, b) => a + b) /
                  lines,
              result.lines
                      .map(
                        (l) => l.axis == LineAxis.column
                            ? l.index.toDouble()
                            : 3.5,
                      )
                      .reduce((a, b) => a + b) /
                  lines,
            ),
            resolve + Motion.meterSparkLaunch,
            null,
          ),
      ];
      final sparks = <SparkCue>[];
      for (final (i, (source, start, color)) in sources.indexed) {
        final at =
            sparks.isEmpty || start >= sparks.last.start + Motion.meterSparkGap
            ? start
            : sparks.last.start + Motion.meterSparkGap;
        sparks.add(
          SparkCue(
            source: source,
            start: at,
            facet: math.min(facetsBefore + i, 2),
            color: color,
          ),
        );
      }
      final filled = meterEvent?.filled ?? false;
      final pendingAfter = (pendingBefore || filled) && dischargeSlot == null;
      Duration? discharge;
      if (dischargeSlot != null) {
        // A meter that was already full discharges as the piece is
        // dropped (S24b, D058: it waited for the landing).
        discharge = filled && sparks.isNotEmpty
            ? sparks.last.arrive + Motion.meterFullHold
            : Duration.zero;
        arrivals.add(ArrivalCue(dischargeSlot, discharge + Motion.meterSpark));
      }
      meter = MeterCue(
        facetsBefore: facetsBefore,
        facetsAfter: facets(meterEvent?.to ?? meterBefore, pendingAfter),
        sparks: sparks,
        filled: filled,
        discharge: discharge,
        dischargeSlot: dischargeSlot,
      );
    }

    final texts = <ScoreTextCue>[
      if (clears.isNotEmpty && result.points > 0)
        ScoreTextCue(
          points: result.points,
          start: resolve,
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
          start: resolve,
          row: center.$1,
          col: center.$2,
          color: prismLines.first.dominantColor!,
          factor: prismFactor,
        ),
    ];

    // §8.4 (S24b, D058): drops wait during a hitstop and, after a clear of
    // 200 ms or more, until its last cell has flashed (before S24b: until
    // it had faded). The next piece may land while the shards fly; a
    // fading cell under a new block is no longer drawn
    // (`EventPlayer.paintBoardEffects`). Pickup always stays free.
    final clearEnd = clears.isEmpty
        ? Duration.zero
        : clears
              .map((c) => c.start + Motion.clearFlash + Motion.clearFade)
              .reduce((a, b) => a > b ? a : b);
    final flashEnd = clears.isEmpty
        ? Duration.zero
        : clears
              .map((c) => c.start + Motion.clearFlash)
              .reduce((a, b) => a > b ? a : b);
    final clearLength = clearEnd - resolve;
    final lockUntil = clearLength >= const Duration(milliseconds: 200)
        ? flashEnd
        : Duration.zero;

    // §4.3 Pristine: once the last cell has left the empty board.
    final pristines = <PristineCue>[
      if (result.eventsOf<Scored>().any((s) => s.breakdown.pristine > 0))
        PristineCue(clears.isEmpty ? resolve : clearEnd),
    ];

    // §4.4: the streak's visuals change as the move resolves.
    StreakCue? streak;
    for (final e in result.eventsOf<StreakChanged>()) {
      if (e.from != e.to) {
        streak = StreakCue(start: resolve, from: e.from, to: e.to);
      }
    }

    var end = land;
    void extend(Duration d) {
      if (d > end) end = d;
    }

    if (recolor != null) extend(recolor.end);
    if (meter != null) extend(meter.end);
    for (final a in arrivals) {
      extend(a.end);
    }
    for (final pr in pristines) {
      extend(pr.end);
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
    for (final c in chainTexts) {
      extend(c.until);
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

    // §5 sounds (S27, P5.3): one cue per moment, following [SoundMap].
    final gameOverAt = result.isGameOver
        ? (clearEnd > land ? clearEnd : land)
        : null;
    final sounds = <SoundCue>[
      SoundCue(land, SoundMap.place(p.placementId)),
      if (recolor != null) SoundCue(recolor.start, SoundMap.recolor),
      for (final pop in {for (final f in fusions) f.popStart})
        SoundCue(pop, const SfxCall(Sfx.fuse)),
      if (lines > 0)
        for (final call in SoundMap.lineClear(
          lines: lines,
          prism: prismLines.isNotEmpty,
          streak:
              streak?.to ??
              result.eventsOf<StreakChanged>().firstOrNull?.to ??
              1,
        ))
          SoundCue(resolve, call),
      for (final b in waveFirst.values)
        SoundCue(b.start, SoundMap.burstWave(b.depth)),
      if (meter != null)
        for (final s in meter.sparks)
          SoundCue(s.arrive, const SfxCall(Sfx.meter)),
      for (final a in arrivals)
        SoundCue(a.start, const SfxCall(Sfx.prismArrive)),
      for (final pr in pristines)
        SoundCue(pr.start, const SfxCall(Sfx.pristine)),
      if (gameOverAt != null) SoundCue(gameOverAt, const SfxCall(Sfx.gameOver)),
    ]..sort((a, b) => a.start.compareTo(b.start));

    return EventTimeline(
      squashes: squashes,
      clears: clears,
      beams: beams,
      shakes: shakes,
      haptics: haptics..sort((a, b) => a.start.compareTo(b.start)),
      sounds: sounds,
      deals: deals,
      texts: texts,
      oddCells: oddCells,
      hitstops: hitstops..sort((a, b) => a.start.compareTo(b.start)),
      fusions: fusions,
      bursts: bursts,
      skyTints: skyTints,
      prismTexts: prismTexts,
      chainTexts: chainTexts,
      recolor: recolor,
      meter: meter,
      arrivals: arrivals,
      pristines: pristines,
      streak: streak,
      resolveStart: resolve,
      lockUntil: lockUntil,
      clearEnd: clearEnd,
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
        sounds: [SoundCue(start, const SfxCall(Sfx.newBest))],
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

  /// The move's sounds, in start order (S27).
  final List<SoundCue> sounds;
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

  /// "CHAIN ×N" callouts, one per chain wave of depth 2 or more (S24b).
  final List<ChainTextCue> chainTexts;

  /// A Prism Piece's recolor wave (S21), which [resolveStart] waits for.
  final RecolorCue? recolor;

  /// The Prism Meter's sparks, fill and discharge this move.
  final MeterCue? meter;

  /// Prism Pieces arriving in the tray (instead of a deal pop-in).
  final List<ArrivalCue> arrivals;
  final List<PristineCue> pristines;

  /// The streak change this move makes, if any (S22).
  final StreakCue? streak;

  /// When the move's resolution (fusions, clears, bursts, score) starts:
  /// the landing, or the end of a Prism Piece's recolor wave.
  final Duration resolveStart;

  /// Drops are held until this time (zero: never locked): the last cleared
  /// cell has flashed (§8.4, S24b). A running hitstop locks them too
  /// (`EventPlayer.isLocked`).
  final Duration lockUntil;

  /// When the last cleared cell has faded (zero: nothing cleared); the
  /// game-over sequence waits for it.
  final Duration clearEnd;

  /// When everything (including the last shard) is over.
  final Duration end;
}

/// Which sound each game moment plays (BUILD_PLAN §5, P5.3; S27, D062).
///
/// [soundsOf] is the table per [GameEvent] type (an exhaustive switch, so a
/// new event type doesn't compile until it has a row); [EventTimeline.build]
/// places the sounds on the move's clock with the effects they belong to.
/// Drag sounds (`pickup`, `invalid`) come from the `DragController` hooks,
/// UI sounds from the kit's buttons.
abstract final class SoundMap {
  /// The sounds [event] plays (an empty list says so on purpose).
  static List<Sfx> soundsOf(GameEvent event) => switch (event) {
    // §4.1: the soft glass tap as the piece lands (3 variations).
    Placed() => const [Sfx.place],
    // The Prism Piece's recolor wave: the glass gliss, softly.
    Recolored() => const [Sfx.prism],
    Fused() => const [Sfx.fuse],
    // §5: the clear's chime (or the Prism gliss) plus the streak's note.
    LinesCleared(:final lines) => [
      if (lines.any((l) => l.isPrism))
        Sfx.prism
      else
        Sfx.clearFor(lines.length),
      Sfx.chime,
    ],
    // §4.3: one per chain wave, pitched up 2 semitones per wave.
    GemBurst() => const [Sfx.burst],
    // The clear's sounds carry the points; no sound of its own.
    Scored() => const [],
    // The streak is heard as the clear's rising note; a break is silent
    // (§4.4: "subtle, not punishing").
    StreakChanged() => const [],
    // A ping per spark reaching its facet.
    MeterChanged(:final from, :final to, :final filled) =>
      to > from || filled ? const [Sfx.meter] : const [],
    // The Prism Piece arriving in the tray; a plain deal is silent.
    Dealt(:final pieces) =>
      pieces.any((p) => p.isPrism) ? const [Sfx.prismArrive] : const [],
    GameOver() => const [Sfx.gameOver],
  };

  /// The landing tap: one of 3 variations, by placement.
  static SfxCall place(int placementId) =>
      SfxCall(Sfx.place, variant: placementId % Sfx.place.variants);

  /// The recolor wave's gliss, under a Prism Clear's.
  static const SfxCall recolor = SfxCall(Sfx.prism, gain: 0.6);

  /// A line clear: the size chime (`clear1`..`clear4`), or the Prism gliss
  /// when a line is a Prism line, plus the streak's pentatonic note.
  static List<SfxCall> lineClear({
    required int lines,
    required bool prism,
    required int streak,
  }) => [
    SfxCall(prism ? Sfx.prism : Sfx.clearFor(lines)),
    SfxCall(Sfx.chime, variant: PentatonicScale.noteFor(streak)),
  ];

  /// Chain wave [depth]'s burst, pitched 2 semitones per wave.
  static SfxCall burstWave(int depth) =>
      SfxCall(Sfx.burst, variant: Sfx.burstVariantFor(depth));
}
