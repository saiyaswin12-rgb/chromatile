/// Seeded random numbers for every gameplay draw (BUILD_PLAN §2.8): never use
/// `dart:math` `Random`, so that a seed always replays the same game.
///
/// Algorithm: **xorshift128+** (Vigna 2016 reference, shifts 23/18/5), seeded
/// through **splitmix64**.
///
/// All 64-bit arithmetic is done on pairs of unsigned 32-bit halves, using
/// only operations that are exact both on the Dart VM (64-bit ints) and on
/// the web (dart2js: ints are doubles and bitwise operators truncate to 32
/// bits). So the same seed gives the same sequence on Android and in Chrome.
///
/// [Rng] is a mutable generator; snapshot it with [state] and restore it with
/// [Rng.fromState] (the immutable game state stores the snapshot).
final class Rng {
  /// Seeds the generator from [seed] through splitmix64. Seeds are exact on
  /// every platform within ±2^53.
  factory Rng(int seed) {
    final lo = seed & _mask32;
    final hi = ((seed - lo) ~/ _two32) & _mask32;
    final mix = _SplitMix64(hi, lo);
    mix.next();
    final s0hi = mix.outHi, s0lo = mix.outLo;
    mix.next();
    final s1hi = mix.outHi, s1lo = mix.outLo;
    final rng = Rng._(s0hi, s0lo, s1hi, s1lo);
    if ((s0hi | s0lo | s1hi | s1lo) == 0) rng._s1lo = 1; // never all-zero
    return rng;
  }

  /// Restores a generator from [state] output (4 unsigned 32-bit ints).
  factory Rng.fromState(List<int> state) {
    if (state.length != 4 || state.any((v) => v < 0 || v > _mask32)) {
      throw ArgumentError.value(state, 'state', 'expected 4 uint32 values');
    }
    if (state.every((v) => v == 0)) {
      throw ArgumentError.value(state, 'state', 'all-zero state is invalid');
    }
    return Rng._(state[0], state[1], state[2], state[3]);
  }

  Rng._(this._s0hi, this._s0lo, this._s1hi, this._s1lo);

  static const int _mask32 = 0xFFFFFFFF;
  static const int _two32 = 0x100000000;

  int _s0hi, _s0lo, _s1hi, _s1lo;

  // Result of the last [_next64] call.
  int _outHi = 0, _outLo = 0;

  /// Serializable snapshot: `[s0.hi, s0.lo, s1.hi, s1.lo]` as uint32 values.
  List<int> get state => List.unmodifiable([_s0hi, _s0lo, _s1hi, _s1lo]);

  /// An independent generator with the same state.
  Rng copy() => Rng._(_s0hi, _s0lo, _s1hi, _s1lo);

  /// Advances one xorshift128+ step and stores the 64-bit output in
  /// `_outHi:_outLo`.
  void _next64() {
    // uint64_t s1 = s[0]; const uint64_t s0 = s[1];
    var s1hi = _s0hi, s1lo = _s0lo;
    final s0hi = _s1hi, s0lo = _s1lo;
    // result = s0 + s1
    final sumLo = s0lo + s1lo;
    _outLo = sumLo & _mask32;
    _outHi = (s0hi + s1hi + (sumLo >= _two32 ? 1 : 0)) & _mask32;
    // s[0] = s0;
    _s0hi = s0hi;
    _s0lo = s0lo;
    // s1 ^= s1 << 23;
    final shlHi = ((s1hi << 23) | (s1lo >> 9)) & _mask32;
    final shlLo = (s1lo << 23) & _mask32;
    s1hi = (s1hi ^ shlHi) & _mask32;
    s1lo = (s1lo ^ shlLo) & _mask32;
    // s[1] = s1 ^ s0 ^ (s1 >> 18) ^ (s0 >> 5);
    final s1ShrHi = s1hi >> 18;
    final s1ShrLo = ((s1lo >> 18) | (s1hi << 14)) & _mask32;
    final s0ShrHi = s0hi >> 5;
    final s0ShrLo = ((s0lo >> 5) | (s0hi << 27)) & _mask32;
    _s1hi = (s1hi ^ s0hi ^ s1ShrHi ^ s0ShrHi) & _mask32;
    _s1lo = (s1lo ^ s0lo ^ s1ShrLo ^ s0ShrLo) & _mask32;
  }

  /// The next raw output as 16 lower-case hex digits (debugging and goldens).
  String nextHex64() {
    _next64();
    return _outHi.toRadixString(16).padLeft(8, '0') +
        _outLo.toRadixString(16).padLeft(8, '0');
  }

  /// The upper 32 bits of the next output, in `[0, 2^32)`. (The upper bits of
  /// xorshift128+ are the strongest.)
  int nextUint32() {
    _next64();
    return _outHi;
  }

  /// A uniform int in `[0, max)`, without modulo bias. `max` must be in
  /// `[1, 2^32]`.
  int nextInt(int max) {
    if (max <= 0 || max > _two32) {
      throw RangeError.range(max, 1, _two32, 'max');
    }
    // Reject the top partial bucket so every residue is equally likely.
    final limit = _two32 - (_two32 % max);
    while (true) {
      final v = nextUint32();
      if (v < limit) return v % max;
    }
  }

  /// A uniform double in `[0, 1)` built from the top 53 bits of the output.
  double nextDouble() {
    _next64();
    return (_outHi * 0x200000 + (_outLo >> 11)) / 9007199254740992.0;
  }

  /// Picks an index with probability proportional to its weight. Weights must
  /// be finite and non-negative, with a positive sum. Zero-weight indices are
  /// never returned.
  int weightedIndex(List<double> weights) {
    var total = 0.0;
    for (final w in weights) {
      if (w < 0 || !w.isFinite) {
        throw ArgumentError.value(weights, 'weights', 'negative or not finite');
      }
      total += w;
    }
    if (total <= 0) {
      throw ArgumentError.value(weights, 'weights', 'sum must be positive');
    }
    final target = nextDouble() * total;
    var cumulative = 0.0;
    var lastPositive = -1;
    for (var i = 0; i < weights.length; i++) {
      final w = weights[i];
      if (w == 0) continue;
      cumulative += w;
      lastPositive = i;
      if (target < cumulative) return i;
    }
    return lastPositive; // floating-point rounding at the very top
  }
}

/// splitmix64 (Vigna), used only to expand a seed into xorshift128+ state.
final class _SplitMix64 {
  _SplitMix64(this._hi, this._lo);

  static const int _mask32 = 0xFFFFFFFF;
  static const int _two32 = 0x100000000;

  int _hi, _lo;
  int outHi = 0, outLo = 0;

  void next() {
    // x += 0x9e3779b97f4a7c15
    final lo = _lo + 0x7f4a7c15;
    _lo = lo & _mask32;
    _hi = (_hi + 0x9e3779b9 + (lo >= _two32 ? 1 : 0)) & _mask32;
    var zHi = _hi, zLo = _lo;
    // z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9
    _xorShr(zHi, zLo, 30);
    _mul(_tHi, _tLo, 0xbf58476d, 0x1ce4e5b9);
    zHi = _tHi;
    zLo = _tLo;
    // z = (z ^ (z >> 27)) * 0x94d049bb133111eb
    _xorShr(zHi, zLo, 27);
    _mul(_tHi, _tLo, 0x94d049bb, 0x133111eb);
    zHi = _tHi;
    zLo = _tLo;
    // return z ^ (z >> 31)
    _xorShr(zHi, zLo, 31);
    outHi = _tHi;
    outLo = _tLo;
  }

  int _tHi = 0, _tLo = 0;

  /// `t = z ^ (z >> n)` for 0 < n < 32.
  void _xorShr(int hi, int lo, int n) {
    final shrHi = hi >> n;
    final shrLo = ((lo >> n) | (hi << (32 - n))) & _mask32;
    _tHi = (hi ^ shrHi) & _mask32;
    _tLo = (lo ^ shrLo) & _mask32;
  }

  /// `t = a * b mod 2^64`, using 16-bit limbs so every partial product and
  /// column sum stays below 2^53 (exact as a double on the web).
  void _mul(int aHi, int aLo, int bHi, int bLo) {
    final a0 = aLo & 0xFFFF, a1 = aLo >> 16, a2 = aHi & 0xFFFF, a3 = aHi >> 16;
    final b0 = bLo & 0xFFFF, b1 = bLo >> 16, b2 = bHi & 0xFFFF, b3 = bHi >> 16;
    var col = a0 * b0;
    final r0 = col % 0x10000;
    col = col ~/ 0x10000 + a0 * b1 + a1 * b0;
    final r1 = col % 0x10000;
    col = col ~/ 0x10000 + a0 * b2 + a1 * b1 + a2 * b0;
    final r2 = col % 0x10000;
    col = col ~/ 0x10000 + a0 * b3 + a1 * b2 + a2 * b1 + a3 * b0;
    final r3 = col % 0x10000;
    _tHi = r3 * 0x10000 + r2;
    _tLo = r1 * 0x10000 + r0;
  }
}
