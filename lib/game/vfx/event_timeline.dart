import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;

import '../../core/engine/game_event.dart';
import '../../core/engine/resolution_result.dart';
import '../../core/model/chroma_color.dart';
import '../../services/haptics_service.dart';
import '../../theme/motion.dart';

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
  const ClearCue(this.cell, this.start, this.color, {this.wave = 0});
  final ClearedCell cell;
  final Duration start;
  final ChromaColor? color;

  /// 0 = a line clear; k ≥ 1 = the k-th Gem Burst wave (S16 placeholder
  /// look until S20).
  final int wave;
}

/// A line beam (§4.2) sweeping outward from the drop center along [line].
@immutable
final class BeamCue {
  const BeamCue(this.line, this.start, this.from);
  final ClearedLine line;
  final Duration start;

  /// The index along the line the sweep starts from (the drop center).
  final int from;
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
/// Gem Burst waves follow at `Motion.chainWaveDelay` each; newly dealt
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
    this.lockUntil = Duration.zero,
    this.end = Duration.zero,
  });

  /// The timeline of [result] (an accepted move).
  factory EventTimeline.build(ResolutionResult result) {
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
    for (final e in result.eventsOf<LinesCleared>()) {
      for (final c in e.cells) {
        cleared.add((c.row, c.col));
        clears.add(
          ClearCue(
            c,
            after(land, Motion.clearStagger, dist(c.row, c.col)),
            c.before.color,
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
    // Gem Burst waves (S16 shows them as clears; S20 gives them their own
    // look): wave k starts k × chainWaveDelay after the line clear's last
    // cell starts, staggered outward from the gem's center.
    final lineEnd = clears.isEmpty
        ? land
        : clears.map((c) => c.start).reduce((a, b) => a > b ? a : b);
    final bursts = result.eventsOf<GemBurst>();
    final haptics = <HapticCue>[HapticCue(land, HapticKind.light)];
    for (final b in bursts) {
      final waveStart = lineEnd + Motion.chainWaveDelay * b.depth;
      if (!haptics.any((h) => h.start == waveStart)) {
        haptics.add(HapticCue(waveStart, HapticKind.heavy));
      }
      for (final c in b.cells) {
        cleared.add((c.row, c.col));
        final d = math.max((c.row - b.row).abs(), (c.col - b.col).abs());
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
    final lines = result.linesCleared;
    final shakes = <ShakeCue>[
      if (Motion.shakeFor(lines) > 0) ShakeCue(land, Motion.shakeFor(lines)),
    ];
    if (lines > 0) haptics.add(HapticCue(land, HapticKind.medium));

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
      extend(b.start + Motion.lineBeam);
    }
    for (final s in shakes) {
      extend(s.start + Motion.shakeDecay);
    }
    for (final d in deals) {
      extend(d.start + Motion.dealPop);
    }

    return EventTimeline(
      squashes: squashes,
      clears: clears,
      beams: beams,
      shakes: shakes,
      haptics: haptics..sort((a, b) => a.start.compareTo(b.start)),
      deals: deals,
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

  /// Drops are held until this time (zero: never locked).
  final Duration lockUntil;

  /// When everything (including the last shard) is over.
  final Duration end;
}
