// Markdown tables for the rules simulation report (S06b).
//   dart run tool/sim_report.dart [--on LABEL --off LABEL] LABEL=summary.json ...
// Prints a metrics table (one column per run) and the P1.10 target table
// for every heuristic run. With --on/--off, the "color must be strategy"
// target compares the two runs' median scores (on ≥ 1.25 × off).
import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  String? on;
  String? off;
  final runs = <String, Map<String, Object?>>{};
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--on':
        on = args[++i];
      case '--off':
        off = args[++i];
      default:
        final eq = args[i].indexOf('=');
        runs[args[i].substring(0, eq)] = (jsonDecode(
          File(args[i].substring(eq + 1)).readAsStringSync(),
        ) as Map).cast();
    }
  }

  Object? at(Map<String, Object?> s, String path) {
    Object? v = s;
    for (final k in path.split('.')) {
      v = (v! as Map)[k];
    }
    return v;
  }

  String pct(Object? v) => '${((v! as num) * 100).toStringAsFixed(1)}%';
  String num1(Object? v) => (v! as num).toStringAsFixed(1);
  String int0(Object? v) => (v! as num).round().toString();

  final rows = <(String, String, String Function(Object?))>[
    ('Games', 'games', int0),
    ('Placements p10 / p50 / p90', '', int0),
    ('Score p10', 'score.p10', int0),
    ('Score p25', 'score.p25', int0),
    ('Score p50', 'score.p50', int0),
    ('Score p75', 'score.p75', int0),
    ('Score p90', 'score.p90', int0),
    ('Score p97', 'score.p97', int0),
    ('Lines cleared per run', 'linesPerRun', num1),
    ('Purity ≤ 4', 'purityShare.<=4', pct),
    ('Purity 5', 'purityShare.5', pct),
    ('Purity 6', 'purityShare.6', pct),
    ('Purity 7', 'purityShare.7', pct),
    ('Purity 8 (Prism line)', 'purityShare.8', pct),
    ('Prism lines per run', 'prismLinesPerRun', num1),
    ('Runs with ≥ 1 Prism Clear', 'runsWithPrismLine', pct),
    ('Meter charge per run: Prism lines', 'meterChargePerRun.prismLines', num1),
    ('Meter charge per run: bursts', 'meterChargePerRun.bursts', num1),
    (
      'Meter charge per run: 3+ line clears',
      'meterChargePerRun.bigClears',
      num1,
    ),
    ('Prism Pieces per run', 'prismPiecesPerRun', num1),
    ('Runs with ≥ 1 Prism Piece', 'runsWithPrismPiece', pct),
    ('Gems formed p50 (mean)', '', int0),
    ('Gems burst p50 (mean)', '', int0),
    ('Runs with ≥ 1 Gem Burst', 'runsWithGemBurst', pct),
    ('Pristine boards per run', 'pristinesPerRun', num1),
    (
      'Score share, median run: placement',
      'scoreSourcesMedianRun.placement',
      pct,
    ),
    (
      'Score share, median run: line base',
      'scoreSourcesMedianRun.lineBase',
      pct,
    ),
    ('Score share, median run: purity', 'scoreSourcesMedianRun.purity', pct),
    ('Score share, median run: bursts', 'scoreSourcesMedianRun.bursts', pct),
    (
      'Score share, median run: Pristine',
      'scoreSourcesMedianRun.pristine',
      pct,
    ),
    ('Max chain depth 0 (no burst)', 'maxChainDepth.0', pct),
    ('Max chain depth 1', 'maxChainDepth.1', pct),
    ('Max chain depth 2', 'maxChainDepth.2', pct),
    ('Max chain depth 3', 'maxChainDepth.3', pct),
    ('Max chain depth 4+', 'maxChainDepth.4+', pct),
    ('Game over with 1 piece left', 'gameOverPiecesLeft.1', pct),
    ('Game over with 2 pieces left', 'gameOverPiecesLeft.2', pct),
    ('Game over with 3 pieces left', 'gameOverPiecesLeft.3', pct),
    ('Deals re-rolled (mercy)', 'mercy.dealsRerolled', pct),
    (
      'Re-rolls per deal',
      'mercy.rerollsPerDeal',
      (v) => (v! as num).toStringAsFixed(3),
    ),
    ('Deals out of re-rolls', 'mercy.dealsExhausted', pct),
  ];

  final out = StringBuffer()
    ..writeln('| Metric | ${runs.keys.join(' | ')} |')
    ..writeln('|---|${List.filled(runs.length, '---').join('|')}|');
  for (final (name, path, fmt) in rows) {
    final cells = [
      for (final s in runs.values)
        switch (name) {
          'Placements p10 / p50 / p90' =>
            '${int0(at(s, 'placements.p10'))} / ${int0(at(s, 'placements.p50'))} / ${int0(at(s, 'placements.p90'))}',
          'Gems formed p50 (mean)' =>
            '${int0(at(s, 'gemsFormed.p50'))} (${num1(at(s, 'gemsFormed.mean'))})',
          'Gems burst p50 (mean)' =>
            '${int0(at(s, 'gemsBurst.p50'))} (${num1(at(s, 'gemsBurst.mean'))})',
          _ => fmt(at(s, path)),
        },
    ];
    out.writeln('| $name | ${cells.join(' | ')} |');
  }

  for (final e in runs.entries) {
    final targets = e.value['targets'] as List?;
    if (targets == null) continue;
    out
      ..writeln()
      ..writeln('**Targets: ${e.key}**')
      ..writeln()
      ..writeln('| Target | Goal | Value | Result |')
      ..writeln('|---|---|---|---|');
    for (final t in targets.cast<Map<String, Object?>>()) {
      final v = t['value']! as num;
      final shown =
          v <= 1 &&
              (t['name']! as String).contains(RegExp('Runs|source|purity'))
          ? pct(v)
          : v.toString();
      out.writeln(
        '| ${t['name']} | ${t['target']} | $shown | '
        '${t['pass'] == true ? '✅ met' : '❌ missed'} |',
      );
    }
    if (e.key == on && off != null && runs[off] != null) {
      final a = (at(e.value, 'score.p50')! as num).toDouble();
      final b = (at(runs[off]!, 'score.p50')! as num).toDouble();
      final ratio = b == 0 ? double.infinity : a / b;
      out.writeln(
        '| Color must be strategy: median score vs `$off` | ≥ +25% | '
        '${a.round()} vs ${b.round()} (${((ratio - 1) * 100).toStringAsFixed(1)}%) | '
        '${ratio >= 1.25 ? '✅ met' : '❌ missed'} |',
      );
    }
  }
  stdout.write(out);
}
