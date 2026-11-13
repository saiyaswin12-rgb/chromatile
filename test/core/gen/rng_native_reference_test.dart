// Cross-checks Rng (32-bit-half arithmetic) against the published
// splitmix64 / xorshift128+ C code written with native 64-bit ints. Native
// 64-bit literals don't compile to JavaScript, so this file is VM-only; the
// golden tests in rng_test.dart run on both platforms.
@TestOn('vm')
library;

import 'package:chromatile/core/gen/rng.dart';
import 'package:test/test.dart';

/// Reference implementation with native 64-bit ints (Dart VM only): the
/// published splitmix64 and xorshift128+ C code, line for line.
class NativeXorshift128Plus {
  NativeXorshift128Plus(int seed) {
    var x = seed;
    int splitmix() {
      x += 0x9e3779b97f4a7c15;
      var z = x;
      z = (z ^ (z >>> 30)) * 0xbf58476d1ce4e5b9;
      z = (z ^ (z >>> 27)) * 0x94d049bb133111eb;
      return z ^ (z >>> 31);
    }

    s0 = splitmix();
    s1 = splitmix();
  }

  late int s0, s1;

  int next() {
    var a = s0;
    final b = s1;
    final result = a + b;
    s0 = b;
    a ^= a << 23;
    s1 = a ^ b ^ (a >>> 18) ^ (b >>> 5);
    return result;
  }
}

String hex64(int v) =>
    (v >>> 32).toRadixString(16).padLeft(8, '0') +
    (v & 0xFFFFFFFF).toRadixString(16).padLeft(8, '0');

void main() {
  group('Rng vs native 64-bit reference', () {
    test('matches a native 64-bit reference for many seeds', () {
      for (final seed in [0, 1, 42, -1, -7, 123456789, 1 << 40, 1 << 52]) {
        final ours = Rng(seed);
        final ref = NativeXorshift128Plus(seed);
        for (var i = 0; i < 1000; i++) {
          expect(ours.nextHex64(), hex64(ref.next()), reason: 'seed $seed');
        }
      }
    });

    test('splitmix64 seeding matches the published vector for seed 0', () {
      // splitmix64 with state 0: first output 0xe220a8397b1dcdaf.
      final ref = NativeXorshift128Plus(0);
      expect(hex64(ref.s0), 'e220a8397b1dcdaf');
      expect(Rng(0).state.sublist(0, 2), [0xe220a839, 0x7b1dcdaf]);
    });
  });
}
