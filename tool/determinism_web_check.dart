// Cross-platform determinism check (S06, P1.9): plays the 100 seeded
// heuristic-bot games of test/core/bot/determinism_test.dart and compares
// each event-log hash with the recorded constants, so the VM and dart2js
// are proved to produce identical games.
//   VM:  dart run tool/determinism_web_check.dart
//   Web: dart compile js -O2 -o build/determinism_web_check.js tool/determinism_web_check.dart
//        node build/determinism_web_check.js
// Pass `record` (VM only) to print fresh constants after an intended rule
// change (log the change in DECISIONS.md).
// Exits with an error on any mismatch.
// Console output is the point of this CLI check, and dart:io stdout is not
// available under dart2js.
// ignore_for_file: avoid_print

import 'package:chromatile/core/core.dart';

import '../test/core/bot/determinism_hashes.dart';

void main(List<String> args) {
  final record = args.contains('record');
  final hashes = <String>[];
  final sw = Stopwatch()..start();
  for (var i = 0; i < determinismGames; i++) {
    final run = BotPlayer.heuristic().play(seed: determinismSeed(i));
    hashes.add(run.eventLogHash);
  }
  if (record) {
    print('const List<String> determinismHashes = [');
    for (var i = 0; i < hashes.length; i += 6) {
      final row = hashes.skip(i).take(6).map((h) => "'$h'").join(', ');
      print('  $row,');
    }
    print('];');
    return;
  }
  var mismatches = 0;
  for (var i = 0; i < hashes.length; i++) {
    if (i >= determinismHashes.length || hashes[i] != determinismHashes[i]) {
      mismatches++;
      print(
        'seed ${determinismSeed(i)}: got ${hashes[i]}, '
        'expected ${i < determinismHashes.length ? determinismHashes[i] : '-'}',
      );
    }
  }
  print('${hashes.length} games in ${sw.elapsedMilliseconds} ms');
  if (mismatches > 0 || determinismHashes.length != hashes.length) {
    print('DETERMINISM CHECK MISMATCH ($mismatches)');
    throw StateError('determinism mismatch');
  }
  print('DETERMINISM CHECK OK');
}
