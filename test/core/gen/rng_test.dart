import 'package:chromatile/core/gen/rng.dart';
import 'package:test/test.dart';

/// Golden first 10 raw outputs for seed 42 (recorded in S03). These must
/// never change: saved games, Daily seeds and replays depend on them.
const List<String> seed42Hex = [
  'e6c71559e2525f98',
  'b058533f2de1e247',
  'b9ce3f9922d00c78',
  'e388dbc5079ed02b',
  'f13f58b2dfa8a228',
  '28abf8ccf4b5d58e',
  '7af7d9a85738b436',
  'e936886b2ed34708',
  'c42f554e218d73a6',
  '2044e3b59e4022be',
];

/// Golden first 10 `nextInt(100)` values for seed 42.
const List<int> seed42Int100 = [9, 95, 57, 89, 30, 88, 64, 95, 66, 53];

void main() {
  group('Rng (xorshift128+ / splitmix64)', () {
    test('seed 42 always gives the same first 10 raw values (golden)', () {
      final rng = Rng(42);
      expect([for (var i = 0; i < 10; i++) rng.nextHex64()], seed42Hex);
    });

    test('seed 42 always gives the same first 10 nextInt(100) (golden)', () {
      final rng = Rng(42);
      expect([for (var i = 0; i < 10; i++) rng.nextInt(100)], seed42Int100);
    });

    test('nextUint32 is the upper half of the raw output', () {
      final rng = Rng(42);
      expect(
        [for (var i = 0; i < 10; i++) rng.nextUint32()],
        [for (final h in seed42Hex) int.parse(h.substring(0, 8), radix: 16)],
      );
    });

    test('different seeds give different sequences', () {
      final a = Rng(1), b = Rng(2);
      expect([
        for (var i = 0; i < 5; i++) a.nextHex64(),
      ], isNot([for (var i = 0; i < 5; i++) b.nextHex64()]));
    });

    test('state round-trip resumes the exact sequence', () {
      final rng = Rng(2026);
      for (var i = 0; i < 37; i++) {
        rng.nextUint32();
      }
      final saved = List<int>.of(rng.state);
      final expected = [for (var i = 0; i < 20; i++) rng.nextHex64()];
      final restored = Rng.fromState(saved);
      expect([for (var i = 0; i < 20; i++) restored.nextHex64()], expected);
    });

    test('state is 4 uint32 values; copy is independent', () {
      final rng = Rng(7);
      expect(rng.state, hasLength(4));
      expect(rng.state.every((v) => v >= 0 && v <= 0xFFFFFFFF), isTrue);
      expect(() => rng.state[0] = 1, throwsUnsupportedError);
      final twin = rng.copy();
      expect(twin.nextHex64(), rng.nextHex64());
      twin.nextHex64();
      expect(twin.state, isNot(rng.state));
    });

    test('fromState rejects malformed or all-zero state', () {
      expect(() => Rng.fromState([1, 2, 3]), throwsArgumentError);
      expect(() => Rng.fromState([0, 0, 0, 0]), throwsArgumentError);
      expect(() => Rng.fromState([-1, 0, 0, 1]), throwsArgumentError);
      expect(() => Rng.fromState([0x100000000, 0, 0, 1]), throwsArgumentError);
    });

    test('nextInt stays in range and rejects bad bounds', () {
      final rng = Rng(99);
      for (final max in [1, 2, 3, 7, 64, 1000, 0x100000000]) {
        for (var i = 0; i < 200; i++) {
          final v = rng.nextInt(max);
          expect(v, inInclusiveRange(0, max - 1));
        }
      }
      expect(() => rng.nextInt(0), throwsRangeError);
      expect(() => rng.nextInt(-3), throwsRangeError);
      expect(() => rng.nextInt(0x100000001), throwsRangeError);
    });

    test('nextInt is roughly uniform (chi-square, 5 buckets)', () {
      final rng = Rng(5);
      const n = 50000;
      final counts = List.filled(5, 0);
      for (var i = 0; i < n; i++) {
        counts[rng.nextInt(5)]++;
      }
      const expected = n / 5;
      final chi = counts
          .map((c) => (c - expected) * (c - expected) / expected)
          .reduce((a, b) => a + b);
      expect(chi, lessThan(18.47)); // p = 0.001 at 4 degrees of freedom
    });

    test('nextDouble is in [0, 1) with mean near 0.5', () {
      final rng = Rng(11);
      var sum = 0.0;
      for (var i = 0; i < 20000; i++) {
        final d = rng.nextDouble();
        expect(d, greaterThanOrEqualTo(0));
        expect(d, lessThan(1));
        sum += d;
      }
      expect(sum / 20000, closeTo(0.5, 0.01));
    });

    test('weightedIndex follows the weights and skips zero weights', () {
      final rng = Rng(3);
      const weights = [0.55, 0.40, 0.05, 0.0];
      final counts = List.filled(weights.length, 0);
      const n = 40000;
      for (var i = 0; i < n; i++) {
        counts[rng.weightedIndex(weights)]++;
      }
      expect(counts[3], 0);
      for (var i = 0; i < 3; i++) {
        expect(counts[i] / n, closeTo(weights[i], 0.01));
      }
      expect(Rng(1).weightedIndex([0, 0, 2]), 2);
    });

    test('weightedIndex rejects invalid weights', () {
      final rng = Rng(1);
      expect(() => rng.weightedIndex([]), throwsArgumentError);
      expect(() => rng.weightedIndex([0, 0]), throwsArgumentError);
      expect(() => rng.weightedIndex([1, -1]), throwsArgumentError);
      expect(() => rng.weightedIndex([double.nan]), throwsArgumentError);
    });

    test('same seed, same mixed call sequence', () {
      List<num> draw(Rng r) => [
        r.nextInt(37),
        r.nextDouble(),
        r.weightedIndex([1, 2, 3]),
        r.nextUint32(),
      ];
      final a = Rng(424242), b = Rng(424242);
      for (var i = 0; i < 50; i++) {
        expect(draw(a), draw(b));
      }
    });
  });
}
