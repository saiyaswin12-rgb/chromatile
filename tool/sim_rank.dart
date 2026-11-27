// Ranks tuning candidates against the P1.10 targets (S23, BUILD_PLAN P4.5).
//
//   dart run tool/sim_rank.dart NAME=on.json,off.json ... [--skip-gems]
//                                [--medals on.json]
//
// Each candidate is a pair of `tool/simulate.dart` summaries from the same
// overrides and seeds: the heuristic bot with its color weights on and off
// (the off run is needed for the "color must be strategy" target).
//
// Prints a markdown table ranked by (targets missed, distance + change), so
// "closest to the target centres with the smallest total change" (§0.5) is
// one number:
// - distance = Σ over the 8 targets. Range targets (median placements 45–90,
//   median Gems 2–6) count |value − centre| / half-width even when met, so
//   the centre is preferred. One-sided targets count their normalised
//   shortfall, 0 when met.
// - change = Σ over the overridden GameConfig fields of the relative change
//   |new − old| / |old| (|Δ| when old is 0); a tier table counts the sum of
//   its |Δweight| over the sum of its weights.
// --skip-gems leaves the "median Gems 2–6" target out of the missed count
// and the distance (a sensitivity view when no number set can reach it).
// With --medals, also prints the Daily medal thresholds (§2.9): the run's
// score p50 / p75 / p90 / p97, each rounded to the nearest 100.
import 'dart:convert';
import 'dart:io';

import 'package:chromatile/core/core.dart';

void main(List<String> args) {
  final cands = <_Candidate>[];
  String? medals;
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--skip-gems') {
      _Targets.skipGems = true;
      continue;
    }
    if (args[i] == '--medals') {
      medals = args[++i];
      continue;
    }
    final eq = args[i].indexOf('=');
    final files = args[i].substring(eq + 1).split(',');
    cands.add(
      _Candidate(args[i].substring(0, eq), _load(files[0]), _load(files[1])),
    );
  }

  cands.sort((a, b) {
    final m = a.missed.compareTo(b.missed);
    if (m != 0) return m;
    final d = (a.distance + a.change).compareTo(b.distance + b.change);
    if (d != 0) return d;
    return a.change.compareTo(b.change);
  });

  String pct(double v) => '${(v * 100).toStringAsFixed(1)}%';
  final out = StringBuffer()
    ..writeln(
      '| Rank | Set | Change (old → new) | Median placements | Median Gems | '
      'Prism Clear runs | Prism Piece runs | Gem Burst runs | '
      'Largest source | Purity ≥ 5 | Color on vs off | Median score | '
      'Missed | Distance | Change | Distance + change |',
    )
    ..writeln('|${List.filled(16, '---').join('|')}|');
  for (final (i, c) in cands.indexed) {
    String mark(bool ok) => ok ? '' : ' ❌';
    final t = c.values;
    out.writeln(
      '| ${i + 1} | ${c.name} | ${c.describeChange()} '
      '| ${t.placements.round()}${mark(t.placementsOk)} '
      '| ${t.gems.round()}${mark(t.gemsOk)} '
      '| ${pct(t.prismClear)}${mark(t.prismClear >= 0.60)} '
      '| ${pct(t.prismPiece)}${mark(t.prismPiece >= 0.70)} '
      '| ${pct(t.gemBurst)}${mark(t.gemBurst >= 0.70)} '
      '| ${t.topSource} ${pct(t.topShare)}${mark(t.topShare <= 0.50)} '
      '| ${pct(t.purity5)}${mark(t.purity5 >= 0.25)} '
      '| +${pct(t.colorGain)}${mark(t.colorGain >= 0.25)} '
      '| ${t.medianScore} | ${c.missed} '
      '| ${c.distance.toStringAsFixed(2)} | ${c.change.toStringAsFixed(2)} '
      '| ${(c.distance + c.change).toStringAsFixed(2)} |',
    );
  }
  stdout.write(out);

  if (medals != null) {
    final s = (_load(medals)['score']! as Map).cast<String, num>();
    int r(String p) => ((s[p]! / 100).round() * 100);
    stdout.writeln(
      '\nDaily medals from ${medals.split('/').last} '
      '(p50 / p75 / p90 / p97, nearest 100): '
      'bronze ${r('p50')} · silver ${r('p75')} · gold ${r('p90')} · '
      'prism ${r('p97')}  (raw ${s['p50']} / ${s['p75']} / ${s['p90']} / '
      '${s['p97']})',
    );
  }
}

Map<String, Object?> _load(String path) =>
    (jsonDecode(File(path).readAsStringSync()) as Map).cast();

final class _Targets {
  static bool skipGems = false;

  _Targets(Map<String, Object?> on, Map<String, Object?> off) {
    double g(Map<String, Object?> s, String a, [String? b]) {
      final v = s[a];
      if (b == null) return (v! as num).toDouble();
      return ((v! as Map)[b] as num).toDouble();
    }

    placements = g(on, 'placements', 'p50');
    gems = g(on, 'gemsFormed', 'p50');
    prismClear = g(on, 'runsWithPrismLine');
    prismPiece = g(on, 'runsWithPrismPiece');
    gemBurst = g(on, 'runsWithGemBurst');
    final src = (on['scoreSourcesMedianRun']! as Map).cast<String, num>();
    final top = src.entries.reduce((a, b) => a.value >= b.value ? a : b);
    topSource = top.key;
    topShare = top.value.toDouble();
    purity5 = g(on, 'purity5plus');
    medianScore = g(on, 'score', 'p50').round();
    colorGain = g(on, 'score', 'p50') / g(off, 'score', 'p50') - 1;
  }

  late final double placements;
  late final double gems;
  late final double prismClear;
  late final double prismPiece;
  late final double gemBurst;
  late final String topSource;
  late final double topShare;
  late final double purity5;
  late final int medianScore;
  late final double colorGain;

  bool get placementsOk => placements >= 45 && placements <= 90;
  bool get gemsOk => gems >= 2 && gems <= 6;

  int get missed => [
    placementsOk,
    skipGems || gemsOk,
    prismClear >= 0.60,
    prismPiece >= 0.70,
    gemBurst >= 0.70,
    topShare <= 0.50,
    purity5 >= 0.25,
    colorGain >= 0.25,
  ].where((ok) => !ok).length;

  double get distance {
    double atLeast(double v, double t) => v >= t ? 0 : (t - v) / t;
    return (placements - 67.5).abs() / 22.5 +
        (skipGems ? 0 : (gems - 4).abs() / 2) +
        atLeast(prismClear, 0.60) +
        atLeast(prismPiece, 0.70) +
        atLeast(gemBurst, 0.70) +
        (topShare <= 0.50 ? 0 : (topShare - 0.50) / 0.50) +
        atLeast(purity5, 0.25) +
        atLeast(colorGain, 0.25);
  }
}

final class _Candidate {
  _Candidate(this.name, Map<String, Object?> on, Map<String, Object?> off)
    : overrides = (on['overrides']! as Map).cast(),
      values = _Targets(on, off) {
    if (jsonEncode(on['overrides']) != jsonEncode(off['overrides']) ||
        on['seedStart'] != off['seedStart'] ||
        on['games'] != off['games']) {
      throw ArgumentError('$name: the on and off runs differ');
    }
  }

  final String name;
  final Map<String, Object?> overrides;
  final _Targets values;

  int get missed => values.missed;
  double get distance => values.distance;

  static final Map<String, Object?> _defaults = _configJson(const GameConfig());

  static Map<String, Object?> _configJson(GameConfig c) => {
    'colorBiasProbability': c.colorBiasProbability,
    'colorBiasSmoothing': c.colorBiasSmoothing,
    'allFitScoreLimit': c.allFitScoreLimit,
    'mercyRerolls': c.mercyRerolls,
    'gemBurstPoints': c.gemBurstPoints,
    'burstCellPoints': c.burstCellPoints,
    'meterSize': c.meterSize,
    'bigClearLines': c.bigClearLines,
    'pristineBonus': c.pristineBonus,
    'tierBands': [
      for (final b in c.tierBands) [b.minScore, b.t1, b.t2, b.t3],
    ],
  };

  double get change {
    var sum = 0.0;
    for (final MapEntry(:key, :value) in overrides.entries) {
      final old = _defaults[key];
      if (old == null) {
        throw ArgumentError('sim_rank: no default for $key; add it');
      }
      if (key == 'tierBands') {
        var d = 0.0;
        var total = 0.0;
        final o = (old as List).cast<List<num>>();
        final n = (value! as List).cast<List<Object?>>();
        for (var b = 0; b < o.length; b++) {
          for (var w = 1; w < 4; w++) {
            d += ((n[b][w]! as num) - o[b][w]).abs();
            total += o[b][w];
          }
        }
        sum += d / total;
      } else {
        final o = (old as num).toDouble();
        final v = (value! as num).toDouble();
        sum += o == 0 ? (v - o).abs() : (v - o).abs() / o.abs();
      }
    }
    return sum;
  }

  String describeChange() {
    if (overrides.isEmpty) return 'none (current config)';
    String fmt(Object? v) => v is List
        ? v
              .map(
                (b) => b is List
                    ? b
                          .skip(1)
                          .map((x) => (x as num).toStringAsFixed(2))
                          .join('/')
                    : '$b',
              )
              .join(', ')
        : '$v';
    return [
      for (final MapEntry(:key, :value) in overrides.entries)
        '$key ${fmt(_defaults[key])} → ${fmt(value)}',
    ].join('; ');
  }
}
