// Picks the seeds for the Phase 4 automated play-test (S24 step 5): the
// first [count] seeds from [from] whose heuristic run shows every
// [P4Moment] (Prism Clear, Gem chain of depth ≥ 2, Prism Piece, streak ≥ 4)
// within the first [drags] moves, the part played by real drag gestures.
//
//   dart run tool/playtest_seeds.dart [from=2400] [count=20] [drags=45]
import '../integration_test/p4_scenarios.dart';

void main(List<String> args) {
  final from = args.isNotEmpty ? int.parse(args[0]) : 2400;
  final count = args.length > 1 ? int.parse(args[1]) : 20;
  final drags = args.length > 2 ? int.parse(args[2]) : 45;
  final seeds = <int>[];
  var tried = 0;
  for (var seed = from; seeds.length < count; seed++) {
    tried++;
    final first = firstMoments(seed, drags);
    if (first.length == P4Moment.values.length) {
      seeds.add(seed);
      final last = first.values.reduce((a, b) => a > b ? a : b);
      // ignore: avoid_print
      print(
        'seed $seed: ${first.map((k, v) => MapEntry(k.name, v))} '
        '(all by move $last)',
      );
    }
  }
  // ignore: avoid_print
  print('$count of $tried seeds: ${seeds.join(', ')}');
}
