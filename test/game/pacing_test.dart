// Pacing guard (S24b, P4.8; D057): how long each move's effects make the
// player wait before the next drop is accepted (`EventPlayer.isLocked`:
// a freeze-frame, or a timeline still before its `lockUntil`), in real
// time, and how long the Prism Piece takes to become usable after the
// move that earns it. GATE-S24 found the effects slow; these medians must
// stay at about half of the S24 values.
//
// Report (the table for docs/reports/P4.md):
//   flutter test test/game/pacing_test.dart --dart-define=PACING_RUNS=200 --dart-define=PACING_REPORT=true
import 'package:chromatile/core/core.dart';
import 'package:chromatile/debug/scenes/game_scenes.dart';
import 'package:chromatile/game/chromatile_game.dart';
import 'package:chromatile/game/vfx/event_player.dart';
import 'package:chromatile/game/vfx/event_timeline.dart';
import 'package:chromatile/game/vfx/particles.dart';
import 'package:chromatile/services/haptics_service.dart';
import 'package:chromatile/theme/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Seeded heuristic-bot runs measured (seeds 1…[_runs]).
const int _runs = int.fromEnvironment('PACING_RUNS', defaultValue: 200);
const bool _report = bool.fromEnvironment('PACING_REPORT');

/// S24b targets for the median waits, in ms (D057: about half of S24's
/// 468 / 750 / 1,258 / 1,140 ms).
const int lineClearTarget = 300;
const int gemBurstTarget = 450;
const int chain3Target = 700;
const int prismReadyTarget = 700;

const GameConfig _config = GameConfig();

enum MoveKind {
  noClear('no clear'),
  lineClear('line clear'),
  prismLine('Prism line'),
  gemBurst('Gem Burst (1 wave)'),
  chain2('chain depth 2'),
  chain3('chain depth 3+'),
  prismPiece('Prism Piece placed');

  const MoveKind(this.label);
  final String label;
}

EventTimeline timelineOf(GameState before, ResolutionResult r) =>
    EventTimeline.build(
      r,
      before: before.board,
      prismFactor: _config.purityFactorFor(GameConfig.boardSize),
      meterBefore: before.meter,
      pendingBefore: before.prismPending,
      bigClearLines: _config.bigClearLines,
    );

MoveKind kindOf(ResolutionResult r, EventTimeline tl) {
  final depth = r.eventsOf<GemBurst>().fold(
    0,
    (m, b) => b.depth > m ? b.depth : m,
  );
  if (tl.recolor != null) return MoveKind.prismPiece;
  if (depth >= 3) return MoveKind.chain3;
  if (depth == 2) return MoveKind.chain2;
  if (depth == 1) return MoveKind.gemBurst;
  if (r.lines.any((l) => l.isPrism)) return MoveKind.prismLine;
  if (r.linesCleared > 0) return MoveKind.lineClear;
  return MoveKind.noClear;
}

/// Real time from the drop until game time [t] of [tl]: every freeze that
/// starts at or before [t] adds its length (one that starts exactly as the
/// lock ends still holds drops, `EventPlayer.isLocked`).
int realMs(EventTimeline tl, Duration t) {
  var us = t.inMicroseconds;
  for (final h in tl.hitstops) {
    if (h.start <= t) us += h.length.inMicroseconds;
  }
  return (us / 1000).round();
}

/// The wait before the next drop after [tl]'s move, in ms.
int dropWait(EventTimeline tl) {
  if (tl.lockUntil > Duration.zero) return realMs(tl, tl.lockUntil);
  // No clear lock: only a freeze at the very start could hold a drop.
  final first = tl.hitstops.where((h) => h.start == Duration.zero);
  return first.isEmpty ? 0 : first.first.length.inMilliseconds;
}

/// The same wait measured by the real [EventPlayer] in 1 ms steps.
int simulatedWait(EventTimeline tl) {
  final player = EventPlayer(
    particles: ParticleSystem(capacity: 1),
    layout: () => null,
  )..play(tl);
  var ms = 0;
  while (player.isLocked && ms < 10000) {
    player.update(0.001);
    ms++;
  }
  return ms;
}

/// The Prism Piece dealt by [tl]'s move is drawn (and usable) from here, ms.
int? prismReady(EventTimeline tl) =>
    tl.arrivals.isEmpty ? null : realMs(tl, tl.arrivals.first.end);

int percentile(List<int> xs, double p) {
  final s = [...xs]..sort();
  return s[((s.length - 1) * p).round()];
}

final class PacingReport {
  final Map<MoveKind, List<int>> waits = {
    for (final k in MoveKind.values) k: [],
  };
  final List<int> prismReady = [];
  final List<int> lockedPerRun = [];
  final List<int> movesPerRun = [];

  /// The timelines of the locked moves of the first 3 runs, for the
  /// cross-check against the real player.
  final List<EventTimeline> sample = [];

  int median(MoveKind k) => percentile(waits[k]!, 0.5);

  String table() {
    final moves = waits.values.fold(0, (n, l) => n + l.length);
    final b = StringBuffer()
      ..writeln(
        '$_runs heuristic runs, $moves moves, median '
        '${percentile(movesPerRun, 0.5)} placements per run',
      )
      ..writeln('| Move | Share of moves | Median wait | p90 | Max |')
      ..writeln('|---|---|---|---|---|');
    for (final k in MoveKind.values) {
      final w = waits[k]!;
      if (w.isEmpty) continue;
      b.writeln(
        '| ${k.label} | ${(100 * w.length / moves).toStringAsFixed(1)}% | '
        '${percentile(w, 0.5)} ms | ${percentile(w, 0.9)} ms | '
        '${percentile(w, 1)} ms |',
      );
    }
    b
      ..writeln(
        '| Prism Piece usable after the move that deals it '
        '(${prismReady.length} deals) | | ${percentile(prismReady, 0.5)} ms | '
        '${percentile(prismReady, 0.9)} ms | ${percentile(prismReady, 1)} ms |',
      )
      ..writeln(
        'Locked time per run: median '
        '${(percentile(lockedPerRun, 0.5) / 1000).toStringAsFixed(1)} s, p90 '
        '${(percentile(lockedPerRun, 0.9) / 1000).toStringAsFixed(1)} s',
      );
    return b.toString();
  }
}

PacingReport measure(int runs) {
  final bot = BotPlayer.heuristic();
  final report = PacingReport();
  for (var seed = 1; seed <= runs; seed++) {
    final run = bot.play(seed: seed, keepStates: true);
    var before = run.initial;
    var locked = 0;
    for (final t in run.turns) {
      final tl = timelineOf(before, t.result);
      final wait = dropWait(tl);
      report.waits[kindOf(t.result, tl)]!.add(wait);
      final ready = prismReady(tl);
      if (ready != null) report.prismReady.add(ready);
      if (seed <= 3 && wait > 0) report.sample.add(tl);
      locked += wait;
      before = t.after!;
    }
    report.lockedPerRun.add(locked);
    report.movesPerRun.add(run.turns.length);
  }
  return report;
}

EventTimeline presetTimeline(GameState before, (TraySlot, int, int) move) {
  final (slot, row, col) = move;
  final (_, r) = GameEngine().place(before, slot, row, col);
  expect(r.accepted, isTrue);
  return timelineOf(before, r);
}

void main() {
  late PacingReport report;
  late Map<String, EventTimeline> presets;
  setUpAll(() {
    report = measure(_runs);
    presets = {
      'line_clear': presetTimeline(lineClearState(), (TraySlot.left, 7, 7)),
      'prism_clear': presetTimeline(prismClearState(), (TraySlot.left, 2, 3)),
      'gem_burst': presetTimeline(gemBurstState(), gemBurstMove),
      'meter_charge': presetTimeline(meterChargeState(), (TraySlot.left, 2, 3)),
      'prism_recolor': presetTimeline(prismRecolorState(), (
        TraySlot.right,
        4,
        3,
      )),
    };
  });

  test('the wait formula matches the real EventPlayer', () {
    for (final tl in [...presets.values, ...report.sample]) {
      expect(
        (dropWait(tl) - simulatedWait(tl)).abs(),
        lessThanOrEqualTo(1),
        reason: 'lockUntil ${tl.lockUntil}, freezes ${tl.hitstops.length}',
      );
    }
    expect(report.sample, isNotEmpty);
  });

  test('every kind of move is measured', () {
    for (final k in MoveKind.values) {
      expect(report.waits[k], isNotEmpty, reason: k.label);
    }
    expect(report.prismReady, isNotEmpty);
  });

  test('a move without a clear never waits', () {
    expect(report.waits[MoveKind.noClear]!.every((w) => w == 0), isTrue);
  });

  test('median waits meet the S24b targets (about half of S24)', () {
    if (_report) debugPrint(report.table());
    expect(
      report.median(MoveKind.lineClear),
      lessThanOrEqualTo(lineClearTarget),
    );
    expect(report.median(MoveKind.gemBurst), lessThanOrEqualTo(gemBurstTarget));
    expect(report.median(MoveKind.chain3), lessThanOrEqualTo(chain3Target));
    expect(
      percentile(report.prismReady, 0.5),
      lessThanOrEqualTo(prismReadyTarget),
    );
  });

  test('the presets', () {
    if (_report) {
      for (final MapEntry(:key, :value) in presets.entries) {
        debugPrint(
          '$key: wait ${dropWait(value)} ms, effects over '
          '${realMs(value, value.end)} ms, Prism Piece usable '
          '${prismReady(value) ?? '-'} ms',
        );
      }
    }
    // The depth-3 chain preset stays under the chain target.
    expect(dropWait(presets['gem_burst']!), lessThanOrEqualTo(chain3Target));
  });

  group('drop lock (§8.4, S24b)', dropLockTests);
}

/// The drop lock itself (§8.4, S24b): a drop is accepted once the cleared
/// cells have flashed, and a block that lands on a still-fading cell
/// replaces it on screen.
void dropLockTests() {
  test('the next drop is accepted once the cells have flashed; a block '
      'landing on a fading cell replaces it', () {
    final game = ChromatileGame(
      seed: 1,
      initial: lineClearState(),
      haptics: RecordingHaptics(enabled: false),
    );
    // The ember mono completes row 7 and column 7 (7/8 each: no freeze).
    expect(game.place(TraySlot.left, 7, 7).linesCleared, 2);
    final tl = game.lastTimeline!;
    expect(tl.hitstops, isEmpty);
    // The farthest cells, (0, 7) and (7, 0), are 7 cells from the drop.
    expect(
      tl.lockUntil,
      Motion.drop + Motion.clearStagger * 7 + Motion.clearFlash,
    );
    expect(tl.clearEnd, tl.lockUntil + Motion.clearFade);
    game.advance(tl.lockUntil.inMicroseconds / 1e6 - 0.002);
    expect(game.player.isLocked, isTrue);
    game.advance(0.004);
    expect(game.player.isLocked, isFalse);
    // (7, 2) and (7, 1) have flashed and are still fading.
    expect(game.player.showsLeaving(7, 2, current: game.displayBoard), isTrue);
    expect(game.player.showsLeaving(7, 1, current: game.displayBoard), isTrue);
    // The verdant o2 lands on (6, 2)–(7, 3): its block replaces the fading
    // (7, 2); (7, 1) keeps fading until its 200 ms are over.
    expect(game.place(TraySlot.middle, 6, 2).accepted, isTrue);
    expect(game.player.showsLeaving(7, 2, current: game.displayBoard), isFalse);
    expect(game.player.showsLeaving(7, 1, current: game.displayBoard), isTrue);
    game.advance(0.25);
    expect(game.player.showsLeaving(7, 1, current: game.displayBoard), isFalse);
  });
}
