// Rules simulation (S06b, BUILD_PLAN P1.10): plays seeded bot games in a
// pool of isolates and reports the P1.10 metrics and targets.
//
//   dart run tool/simulate.dart [options]
//     --bot greedy|heuristic   bot to play (default heuristic)
//     --games N                games (default 10000)
//     --seed-start S           first seed (default 1); game i uses S + i
//     --isolates K             worker isolates (default 4, the §0.7 limit)
//     --color on|off           heuristic color weights (default on)
//     --set key=value          GameConfig override, repeatable; value is a
//                              number or JSON (lists, e.g. purityFactors)
//     --weights JSON           BotWeights overrides, e.g. '{"holes":-30}'
//     --max-turns N            stop a game after N placements (default 5000)
//     --label NAME             name stored in the summary
//     --out PATH               summary JSON (default build/sim/<label>.json)
//     --trace SEED             instead: write a turn-by-turn ASCII log of
//                              one game to build/sim/trace_<SEED>.txt
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:chromatile/core/core.dart';

Future<void> main(List<String> args) async {
  final opts = _Options.parse(args);
  final config = opts.config;
  final weights = opts.weights;

  if (opts.trace != null) {
    final path = 'build/sim/trace_${opts.trace}.txt';
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync(
        traceGame(opts.trace!, opts.bot, config, weights, opts.maxTurns),
      );
    stdout.writeln('Wrote $path');
    return;
  }

  final sw = Stopwatch()..start();
  final k = opts.isolates.clamp(1, 4);
  final per = (opts.games + k - 1) ~/ k;
  final futures = <Future<List<GameRecord>>>[];
  for (var w = 0; w < k; w++) {
    final from = opts.seedStart + w * per;
    final count = (opts.games - w * per).clamp(0, per);
    if (count == 0) continue;
    final bot = opts.bot;
    final maxTurns = opts.maxTurns;
    futures.add(
      Isolate.run(
        () => [
          for (var s = from; s < from + count; s++)
            playGame(s, bot, config, weights, maxTurns),
        ],
      ),
    );
  }
  final records = [for (final f in await Future.wait(futures)) ...f];
  final summary = summarize(records, config)
    ..['label'] = opts.label
    ..['bot'] = opts.bot.name
    ..['colorWeights'] = weights.usesColor
    ..['weights'] = weights.toJson()
    ..['overrides'] = opts.overrides
    ..['seedStart'] = opts.seedStart
    ..['seconds'] = sw.elapsedMilliseconds / 1000;
  if (opts.bot == BotKind.heuristic) {
    summary['targets'] = evaluateTargets(summary);
  }

  final out = opts.out ?? 'build/sim/${opts.label}.json';
  File(out)
    ..createSync(recursive: true)
    ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(summary));
  stdout.writeln(describe(summary));
  stdout.writeln('Wrote $out (${summary['seconds']} s)');
}

// ── Per-game metrics ─────────────────────────────────────────────────────

/// Everything P1.10 measures about one game.
final class GameRecord {
  int seed = 0;
  int placements = 0;
  int score = 0;
  bool over = false;

  /// Cleared lines by purity p (index 0…8).
  final List<int> purity = List.filled(9, 0);
  int linesCleared = 0;
  int prismLines = 0;
  int clearTurns = 0;

  /// Prism Meter charge earned by source.
  int chargePrism = 0;
  int chargeBurst = 0;
  int chargeBigClear = 0;
  int meterFills = 0;

  int prismPiecesDealt = 0;
  int prismPiecesPlaced = 0;
  int gemsFormed = 0;
  int gemsBurst = 0;
  int maxDepth = 0;
  int pristines = 0;

  /// Score by source, with the streak multiplier spread over the
  /// multiplied sources in proportion.
  double srcPlacement = 0;
  double srcLineBase = 0;
  double srcPurity = 0;
  double srcBursts = 0;
  double srcPristine = 0;

  /// Tray pieces left at game over (1–3); 0 if the game hit the turn cap.
  int piecesLeft = 0;
  int deals = 0;
  int dealsRerolled = 0;
  int rerolls = 0;
  int dealsExhausted = 0;

  Map<String, Object?> toJson() => {
    'seed': seed,
    'placements': placements,
    'score': score,
  };
}

BotPlayer makeBot(BotKind bot, GameConfig config, BotWeights weights) =>
    bot == BotKind.greedy
    ? BotPlayer.greedy(config: config)
    : BotPlayer.heuristic(config: config, weights: weights);

GameRecord playGame(
  int seed,
  BotKind kind,
  GameConfig config,
  BotWeights weights,
  int maxTurns,
) {
  final bot = makeBot(kind, config, weights);
  final run = bot.play(seed: seed, maxTurns: maxTurns);
  final r = GameRecord()
    ..seed = seed
    ..placements = run.placements
    ..score = run.last.score
    ..over = run.last.isOver;
  // The first tray (newGame) is a deal too; it is not in the event log.
  r.deals = 1;
  for (final t in run.turns) {
    var turnBurst = false;
    var turnLines = 0;
    for (final e in t.result.events) {
      switch (e) {
        case Placed(:final piece):
          if (piece.isPrism) r.prismPiecesPlaced++;
        case Fused():
          r.gemsFormed++;
        case LinesCleared(lines: final lines):
          turnLines = lines.length;
          r.linesCleared += lines.length;
          r.clearTurns++;
          for (final l in lines) {
            r.purity[l.purity]++;
            if (l.purity == 8) r.prismLines++;
          }
        case GemBurst(:final depth):
          r.gemsBurst++;
          turnBurst = true;
          if (depth > r.maxDepth) r.maxDepth = depth;
        case Scored(:final breakdown):
          _addSources(r, breakdown, config);
        case MeterChanged(:final filled):
          if (filled) r.meterFills++;
        case Dealt(:final pieces, :final rerolls):
          r.deals++;
          r.prismPiecesDealt += pieces.where((p) => p.isPrism).length;
          if (rerolls > 0) r.dealsRerolled++;
          if (rerolls >= config.mercyRerolls) r.dealsExhausted++;
          r.rerolls += rerolls;
        case Recolored() || StreakChanged() || GameOver():
          break;
      }
    }
    // §2.4 step 10's three charge sources.
    final prismNow = t.result.events
        .whereType<LinesCleared>()
        .expand((e) => e.lines)
        .where((l) => l.purity == 8)
        .length;
    r.chargePrism += prismNow * config.meterChargePerPrismLine;
    if (turnBurst) r.chargeBurst += config.meterChargeForBurst;
    if (turnLines >= config.bigClearLines) {
      r.chargeBigClear += config.meterChargeForBigClear;
    }
  }
  r.piecesLeft = run.last.isOver ? run.last.tray.pieces.length : 0;
  return r;
}

void _addSources(GameRecord r, ScoreBreakdown b, GameConfig config) {
  final n = b.linePoints.length;
  final base = n == 0 ? 0.0 : config.lineBaseFor(n).toDouble();
  final m = b.multiplier;
  r
    ..srcPlacement += b.placement
    ..srcLineBase += base * m
    ..srcPurity += (b.lines - base) * m
    ..srcBursts += (b.bursts + b.burstCells) * m
    ..srcPristine += b.pristine * m;
  if (b.pristine > 0) r.pristines++;
}

// ── Summary ──────────────────────────────────────────────────────────────

double _pct(List<num> sorted, double p) {
  if (sorted.isEmpty) return 0;
  final i = (p / 100 * (sorted.length - 1)).round();
  return sorted[i].toDouble();
}

double _mean(Iterable<num> xs) {
  var s = 0.0;
  var n = 0;
  for (final x in xs) {
    s += x;
    n++;
  }
  return n == 0 ? 0 : s / n;
}

double _share(Iterable<GameRecord> rs, bool Function(GameRecord) f) {
  final list = rs.toList();
  return list.isEmpty ? 0 : list.where(f).length / list.length;
}

Map<String, double> _percentiles(List<num> values) {
  final s = [...values]..sort();
  return {
    for (final p in [10, 25, 50, 75, 90, 97]) 'p$p': _pct(s, p.toDouble()),
    'mean': _mean(s),
  };
}

Map<String, double> _sources(Iterable<GameRecord> rs) {
  var pl = 0.0, lb = 0.0, pu = 0.0, bu = 0.0, pr = 0.0;
  for (final r in rs) {
    pl += r.srcPlacement;
    lb += r.srcLineBase;
    pu += r.srcPurity;
    bu += r.srcBursts;
    pr += r.srcPristine;
  }
  final total = pl + lb + pu + bu + pr;
  double f(double x) => total == 0 ? 0 : x / total;
  return {
    'placement': f(pl),
    'lineBase': f(lb),
    'purity': f(pu),
    'bursts': f(bu),
    'pristine': f(pr),
  };
}

Map<String, Object?> summarize(List<GameRecord> rs, GameConfig config) {
  final byScore = [...rs]..sort((a, b) => a.score.compareTo(b.score));
  // "The median run": the runs between the 45th and 55th score percentile,
  // pooled so one game's luck doesn't decide the score-source target.
  final lo = (byScore.length * 0.45).floor();
  final hi = (byScore.length * 0.55).ceil().clamp(lo + 1, byScore.length);
  final medianBand = byScore.sublist(lo, hi);

  final lines = rs.fold<int>(0, (s, r) => s + r.linesCleared);
  final purity = List<int>.filled(9, 0);
  for (final r in rs) {
    for (var p = 0; p < 9; p++) {
      purity[p] += r.purity[p];
    }
  }
  double lineShare(bool Function(int p) f) {
    var c = 0;
    for (var p = 0; p < 9; p++) {
      if (f(p)) c += purity[p];
    }
    return lines == 0 ? 0 : c / lines;
  }

  final depthHist = <String, double>{
    for (final d in [0, 1, 2, 3]) '$d': _share(rs, (r) => r.maxDepth == d),
    '4+': _share(rs, (r) => r.maxDepth >= 4),
  };
  final deals = rs.fold<int>(0, (s, r) => s + r.deals);

  return {
    'games': rs.length,
    'placements': _percentiles([for (final r in rs) r.placements]),
    'score': _percentiles([for (final r in rs) r.score]),
    'capped': _share(rs, (r) => !r.over),
    'linesPerRun': _mean(rs.map((r) => r.linesCleared)),
    'purityShare': {
      '<=4': lineShare((p) => p <= 4),
      '5': lineShare((p) => p == 5),
      '6': lineShare((p) => p == 6),
      '7': lineShare((p) => p == 7),
      '8': lineShare((p) => p == 8),
    },
    'purity5plus': lineShare((p) => p >= 5),
    'prismLinesPerRun': _mean(rs.map((r) => r.prismLines)),
    'runsWithPrismLine': _share(rs, (r) => r.prismLines > 0),
    'meterChargePerRun': {
      'prismLines': _mean(rs.map((r) => r.chargePrism)),
      'bursts': _mean(rs.map((r) => r.chargeBurst)),
      'bigClears': _mean(rs.map((r) => r.chargeBigClear)),
    },
    'meterFillsPerRun': _mean(rs.map((r) => r.meterFills)),
    'prismPiecesPerRun': _mean(rs.map((r) => r.prismPiecesDealt)),
    'runsWithPrismPiece': _share(rs, (r) => r.prismPiecesDealt > 0),
    'gemsFormed': _percentiles([for (final r in rs) r.gemsFormed]),
    'gemsBurst': _percentiles([for (final r in rs) r.gemsBurst]),
    'runsWithGemBurst': _share(rs, (r) => r.gemsBurst > 0),
    'pristinesPerRun': _mean(rs.map((r) => r.pristines)),
    'scoreSources': _sources(rs),
    'scoreSourcesMedianRun': _sources(medianBand),
    'maxChainDepth': depthHist,
    'gameOverPiecesLeft': {
      for (final k in [1, 2, 3]) '$k': _share(rs, (r) => r.piecesLeft == k),
    },
    'mercy': {
      'dealsRerolled': deals == 0
          ? 0
          : rs.fold<int>(0, (s, r) => s + r.dealsRerolled) / deals,
      'rerollsPerDeal': deals == 0
          ? 0
          : rs.fold<int>(0, (s, r) => s + r.rerolls) / deals,
      'dealsExhausted': deals == 0
          ? 0
          : rs.fold<int>(0, (s, r) => s + r.dealsExhausted) / deals,
    },
    'medianRunScore': medianBand.isEmpty
        ? 0
        : medianBand[medianBand.length ~/ 2].score,
    // Per-game values for the histograms (tool/sim_chart.mjs).
    'raw': {
      'placements': [for (final r in rs) r.placements],
      'score': [for (final r in rs) r.score],
      'gemsFormed': [for (final r in rs) r.gemsFormed],
      'maxDepth': [for (final r in rs) r.maxDepth],
    },
    'purityCounts': purity,
  };
}

/// The P1.10 targets for the heuristic bot (the color-strategy target needs
/// two runs and is checked by tool/sim_report.dart).
List<Map<String, Object?>> evaluateTargets(Map<String, Object?> s) {
  double g(String a, [String? b]) {
    final v = s[a];
    if (b == null) return (v! as num).toDouble();
    return ((v! as Map)[b] as num).toDouble();
  }

  final sources = (s['scoreSourcesMedianRun']! as Map).cast<String, double>();
  final top = sources.entries.reduce((a, b) => a.value >= b.value ? a : b);
  Map<String, Object?> t(String name, String target, num value, bool ok) => {
    'name': name,
    'target': target,
    'value': value,
    'pass': ok,
  };
  final placements = g('placements', 'p50');
  final gems = g('gemsFormed', 'p50');
  return [
    t(
      'Median placements',
      '45–90',
      placements,
      placements >= 45 && placements <= 90,
    ),
    t(
      'Runs with ≥ 1 Prism Clear',
      '≥ 60%',
      g('runsWithPrismLine'),
      g('runsWithPrismLine') >= 0.60,
    ),
    t(
      'Runs with ≥ 1 Prism Piece',
      '≥ 70%',
      g('runsWithPrismPiece'),
      g('runsWithPrismPiece') >= 0.70,
    ),
    t('Median Gems formed per run', '2–6', gems, gems >= 2 && gems <= 6),
    t(
      'Runs with ≥ 1 Gem Burst',
      '≥ 70%',
      g('runsWithGemBurst'),
      g('runsWithGemBurst') >= 0.70,
    ),
    t(
      'Largest score source, median run (${top.key})',
      '≤ 50%',
      top.value,
      top.value <= 0.50,
    ),
    t(
      'Cleared lines at purity ≥ 5',
      '≥ 25%',
      g('purity5plus'),
      g('purity5plus') >= 0.25,
    ),
  ];
}

String describe(Map<String, Object?> s) {
  final b = StringBuffer()
    ..writeln(
      '${s['label']}: ${s['games']} games, bot ${s['bot']}, '
      'color weights ${s['colorWeights']}',
    )
    ..writeln('  placements ${s['placements']}')
    ..writeln('  score ${s['score']}')
    ..writeln('  purity ${s['purityShare']} (≥5: ${s['purity5plus']})')
    ..writeln(
      '  prism lines/run ${s['prismLinesPerRun']}, runs with one '
      '${s['runsWithPrismLine']}',
    )
    ..writeln(
      '  meter charge/run ${s['meterChargePerRun']}, '
      'Prism Pieces/run ${s['prismPiecesPerRun']}, runs with one '
      '${s['runsWithPrismPiece']}',
    )
    ..writeln('  gems formed ${s['gemsFormed']}')
    ..writeln(
      '  gems burst ${s['gemsBurst']}, runs with one '
      '${s['runsWithGemBurst']}',
    )
    ..writeln('  sources ${s['scoreSources']}')
    ..writeln('  sources (median run) ${s['scoreSourcesMedianRun']}')
    ..writeln('  max depth ${s['maxChainDepth']}')
    ..writeln(
      '  game over pieces left ${s['gameOverPiecesLeft']}, '
      'capped ${s['capped']}',
    )
    ..writeln('  mercy ${s['mercy']}');
  final targets = s['targets'] as List?;
  if (targets != null) {
    for (final t in targets.cast<Map<String, Object?>>()) {
      b.writeln(
        '  [${t['pass'] == true ? 'PASS' : 'MISS'}] ${t['name']}: '
        '${t['value']} (target ${t['target']})',
      );
    }
  }
  return b.toString();
}

// ── Trace ────────────────────────────────────────────────────────────────

String traceGame(
  int seed,
  BotKind kind,
  GameConfig config,
  BotWeights weights,
  int maxTurns,
) {
  final bot = makeBot(kind, config, weights);
  final run = bot.play(seed: seed, maxTurns: maxTurns, keepStates: true);
  final b = StringBuffer()
    ..writeln(
      'Seed $seed, ${kind.name} bot, ${run.placements} placements, '
      'final score ${run.last.score}',
    )
    ..writeln()
    ..writeln('Start tray: ${run.initial.tray.pieces.join(', ')}');
  for (var i = 0; i < run.turns.length; i++) {
    final t = run.turns[i];
    final after = t.after!;
    b
      ..writeln()
      ..writeln(
        '— Turn ${i + 1}: ${t.move.slot.name} @ '
        '(${t.move.row}, ${t.move.col})',
      );
    for (final e in t.result.events) {
      final line = switch (e) {
        Placed(:final piece, :final color) =>
          'placed ${piece.isPrism ? 'PRISM PIECE' : piece.shape.id} '
              '${color.name}',
        Recolored(:final row, :final color, :final cells) =>
          'recolored row $row → ${color.name} (${cells.length} cells)',
        Fused(:final gemId, :final color, :final placementIds) =>
          'fused Gem $gemId ${color.name} from placements $placementIds',
        LinesCleared(lines: final lines) =>
          'cleared ${lines.map((l) => '${l.axis.name} ${l.index} p${l.purity}').join(', ')}',
        GemBurst(:final gemId, :final depth) => 'burst Gem $gemId d$depth',
        Scored(:final breakdown, :final total) =>
          'scored +${breakdown.total} → $total',
        StreakChanged(:final to) => 'streak $to',
        MeterChanged(:final to, :final filled) =>
          'meter $to${filled ? ' FILLED' : ''}',
        Dealt(:final pieces, :final rerolls) =>
          'dealt ${pieces.join(', ')} ($rerolls re-rolls)',
        GameOver(:final finalScore) => 'GAME OVER $finalScore',
      };
      b.writeln('  $line');
    }
    b.writeln(after.board.toAscii());
  }
  return b.toString();
}

// ── Options ──────────────────────────────────────────────────────────────

final class _Options {
  BotKind bot = BotKind.heuristic;
  int games = 10000;
  int seedStart = 1;
  int isolates = 4;
  bool color = true;
  final Map<String, Object?> overrides = {};
  Map<String, Object?> weightOverrides = {};
  int maxTurns = 5000;
  String? label;
  String? out;
  int? trace;

  static _Options parse(List<String> args) {
    final o = _Options();
    for (var i = 0; i < args.length; i++) {
      String next() => args[++i];
      switch (args[i]) {
        case '--bot':
          o.bot = BotKind.values.byName(next());
        case '--games':
          o.games = int.parse(next());
        case '--seed-start':
          o.seedStart = int.parse(next());
        case '--isolates':
          o.isolates = int.parse(next());
        case '--color':
          o.color = next() != 'off';
        case '--set':
          final kv = next();
          final eq = kv.indexOf('=');
          o.overrides[kv.substring(0, eq)] = jsonDecode(kv.substring(eq + 1));
        case '--weights':
          o.weightOverrides = (jsonDecode(next()) as Map).cast();
        case '--max-turns':
          o.maxTurns = int.parse(next());
        case '--label':
          o.label = next();
        case '--out':
          o.out = next();
        case '--trace':
          o.trace = int.parse(next());
        default:
          throw ArgumentError('Unknown option ${args[i]}');
      }
    }
    o.label ??=
        '${o.bot.name}${o.bot == BotKind.heuristic && !o.color ? '_nocolor' : ''}';
    return o;
  }

  BotWeights get weights {
    final w = BotWeights.fromJson(weightOverrides);
    return color ? w : w.withoutColor();
  }

  GameConfig get config => applyOverrides(const GameConfig(), overrides);
}

/// [base] with `--set` overrides applied by field name.
GameConfig applyOverrides(GameConfig base, Map<String, Object?> o) {
  int? i(String k) => (o[k] as num?)?.toInt();
  double? d(String k) => (o[k] as num?)?.toDouble();
  List<double>? ld(String k) =>
      (o[k] as List?)?.map((v) => (v as num).toDouble()).toList();
  List<int>? li(String k) =>
      (o[k] as List?)?.map((v) => (v as num).toInt()).toList();
  const known = {
    'placementPointsPerCell',
    'lineBase',
    'lineBaseSixPlus',
    'lineBaseExtraPerLine',
    'purityFactors',
    'gemBurstPoints',
    'gemBurstDepthBonus',
    'burstCellPoints',
    'pristineBonus',
    'streakMultipliers',
    'missLimit',
    'meterSize',
    'meterChargePerPrismLine',
    'meterChargeForBurst',
    'meterChargeForBigClear',
    'bigClearLines',
    'mercyRerolls',
    'allFitScoreLimit',
    'colorBiasProbability',
    'colorBiasSmoothing',
    'tierBands',
  };
  for (final k in o.keys) {
    if (!known.contains(k)) throw ArgumentError('Unknown GameConfig key $k');
  }
  final bands = (o['tierBands'] as List?)?.map((v) {
    final l = (v as List).cast<num>();
    return TierBand(
      minScore: l[0].toInt(),
      t1: l[1].toDouble(),
      t2: l[2].toDouble(),
      t3: l[3].toDouble(),
    );
  }).toList();
  return base.copyWith(
    placementPointsPerCell: i('placementPointsPerCell'),
    lineBase: li('lineBase'),
    lineBaseSixPlus: i('lineBaseSixPlus'),
    lineBaseExtraPerLine: i('lineBaseExtraPerLine'),
    purityFactors: ld('purityFactors'),
    gemBurstPoints: i('gemBurstPoints'),
    gemBurstDepthBonus: d('gemBurstDepthBonus'),
    burstCellPoints: i('burstCellPoints'),
    pristineBonus: i('pristineBonus'),
    streakMultipliers: ld('streakMultipliers'),
    missLimit: i('missLimit'),
    meterSize: i('meterSize'),
    meterChargePerPrismLine: i('meterChargePerPrismLine'),
    meterChargeForBurst: i('meterChargeForBurst'),
    meterChargeForBigClear: i('meterChargeForBigClear'),
    bigClearLines: i('bigClearLines'),
    tierBands: bands,
    mercyRerolls: i('mercyRerolls'),
    allFitScoreLimit: i('allFitScoreLimit'),
    colorBiasProbability: d('colorBiasProbability'),
    colorBiasSmoothing: i('colorBiasSmoothing'),
  );
}
