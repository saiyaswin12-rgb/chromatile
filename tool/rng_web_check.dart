// Cross-platform Rng check (S03): compile to JavaScript and run under Node to
// prove dart2js gives the same sequence as the VM.
//   dart compile js -o build/rng_web_check.js tool/rng_web_check.dart
//   node build/rng_web_check.js
// Exits with code 1 on any mismatch with the goldens in
// test/core/gen/rng_test.dart.
// Console output is the point of this CLI check, and dart:io stdout is not
// available under dart2js.
// ignore_for_file: avoid_print

import 'package:chromatile/core/gen/rng.dart';

void main() {
  const hex = [
    'e6c71559e2525f98', 'b058533f2de1e247', 'b9ce3f9922d00c78', //
    'e388dbc5079ed02b', 'f13f58b2dfa8a228', '28abf8ccf4b5d58e',
    '7af7d9a85738b436', 'e936886b2ed34708', 'c42f554e218d73a6',
    '2044e3b59e4022be',
  ];
  const ints = [9, 95, 57, 89, 30, 88, 64, 95, 66, 53];
  final a = Rng(42);
  final gotHex = [for (var i = 0; i < 10; i++) a.nextHex64()];
  final b = Rng(42);
  final gotInts = [for (var i = 0; i < 10; i++) b.nextInt(100)];
  // Negative and large seeds exercise the seed split.
  final c = Rng(-7);
  final d = Rng(
    4503599627370496,
  ); // 2^52 (a literal: `1 << 52` truncates on JS)
  final extra = '${c.nextHex64()} ${d.nextHex64()} ${Rng(0).state}';
  final ok = gotHex.join() == hex.join() && gotInts.join() == ints.join();
  print('raw:   $gotHex');
  print('int:   $gotInts');
  print('extra: $extra');
  print(ok ? 'RNG WEB CHECK OK' : 'RNG WEB CHECK MISMATCH');
  if (!ok) throw StateError('Rng mismatch');
}
