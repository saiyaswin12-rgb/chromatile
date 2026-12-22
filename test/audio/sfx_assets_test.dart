// SFX asset guard (BUILD_PLAN §5, P5.1, P5.4, §0.6 audio format; SESSIONS S25, S26).
// Every §5 sound and the 10 pentatonic combo chimes exist under
// assets/audio/sfx/ as 44.1 kHz 16-bit mono PCM WAV, without clipping and
// without a click at either end, loudness-normalized (S26): −12 LUFS momentary
// max, peak-safe at −1 dBFS, or peak-bound / at their family's shared level.
// The files come from tool/audio/synth.mjs; `cd tool; node audio/synth.mjs
// --check` proves they match their recipes.
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'loudness.dart';

/// The §5 SFX list (`place` has 3 variations).
const List<String> sfxNames = [
  'pickup', 'place_1', 'place_2', 'place_3', 'invalid', //
  'clear1', 'clear2', 'clear3', 'clear4', 'prism', 'fuse', 'meter',
  'prismArrive', 'pristine', 'newBest', 'gameOver', 'uiTap', 'uiBack',
  'purchase',
];

/// C major pentatonic (C D E G A) over 2 octaves, low to high (§5 musical combo).
const List<String> chimeNames = [
  'chime_c5', 'chime_d5', 'chime_e5', 'chime_g5', 'chime_a5', //
  'chime_c6', 'chime_d6', 'chime_e6', 'chime_g6', 'chime_a6',
];

/// The Gem Burst at each chain wave's pitch (§4.3: +2 semitones per wave, S27).
const List<String> burstNames = [
  'burst', 'burst_up2', 'burst_up4', 'burst_up6', 'burst_up8', //
];

/// Variants of one recipe share one loudness (S26).
const Map<String, List<String>> families = {
  'place': ['place_1', 'place_2', 'place_3'],
  'chime': chimeNames,
  'burst': burstNames,
};

/// §5: −12 LUFS for SFX; −1 dBFS peak ceiling (the synth limits true peak to −1 dBTP).
const double sfxLufs = -12;
const double ceilingDbfs = -1;

class _Wav {
  _Wav(this.samples, this.peak);
  final Float64List samples;
  final int peak;
  double get peakDb => dbfs(peak / 32768);
  late final double lufs = momentaryMaxLufs(samples, 44100);
}

final Map<String, _Wav> _cache = {};

_Wav _read(String name) => _cache.putIfAbsent(name, () {
  final file = File('assets/audio/sfx/$name.wav');
  expect(file.existsSync(), isTrue, reason: 'missing ${file.path}');
  final b = ByteData.sublistView(file.readAsBytesSync());
  String tag(int at) =>
      String.fromCharCodes(List.generate(4, (i) => b.getUint8(at + i)));
  expect(tag(0), 'RIFF');
  expect(tag(8), 'WAVE');
  expect(b.getUint16(20, Endian.little), 1, reason: 'PCM');
  expect(b.getUint16(22, Endian.little), 1, reason: 'mono');
  expect(b.getUint32(24, Endian.little), 44100);
  expect(b.getUint16(34, Endian.little), 16);
  expect(tag(36), 'data');
  final n = b.getUint32(40, Endian.little) ~/ 2;
  final s = Float64List(n);
  var peak = 0;
  for (var i = 0; i < n; i++) {
    final v = b.getInt16(44 + i * 2, Endian.little);
    s[i] = v / 32768;
    if (v.abs() > peak) peak = v.abs();
  }
  return _Wav(s, peak);
});

void main() {
  for (final name in [...sfxNames, ...chimeNames, ...burstNames]) {
    test(
      '$name.wav is a clean, loudness-normalized 44.1 kHz 16-bit mono WAV',
      () {
        final w = _read(name);
        expect(
          w.samples.length,
          greaterThan(44100 ~/ 20),
          reason: 'at least 50 ms',
        );
        // Peak-safe: never over −1 dBFS (29,204), never clipping.
        expect(w.peakDb, lessThanOrEqualTo(ceilingDbfs + 0.01));
        // Never louder than the §5 target, never near silent.
        expect(w.lufs, lessThanOrEqualTo(sfxLufs + 0.2));
        expect(w.lufs, greaterThan(-26));
        final inFamily = families.values.any((f) => f.contains(name));
        if (!inFamily) {
          // At the target, or peak-bound (its peak is at the ceiling).
          expect(
            (w.lufs - sfxLufs).abs() <= 0.2 || w.peakDb >= -2,
            isTrue,
            reason:
                '$name: ${w.lufs.toStringAsFixed(2)} LUFS, '
                'peak ${w.peakDb.toStringAsFixed(2)} dBFS',
          );
        }
        // Faded at both ends: no click when the sound starts or is cut.
        expect(w.samples.first.abs() * 32768, lessThan(64));
        expect(w.samples.last.abs() * 32768, lessThan(64));
      },
    );
  }

  for (final MapEntry(key: family, value: names) in families.entries) {
    test('the $family variants share one loudness', () {
      final levels = [for (final n in names) _read(n).lufs];
      final lo = levels.reduce((a, b) => a < b ? a : b);
      final hi = levels.reduce((a, b) => a > b ? a : b);
      expect(hi - lo, lessThanOrEqualTo(0.2), reason: '$levels');
      // The shared level is the target, or one variant is peak-bound.
      expect(
        (hi - sfxLufs).abs() <= 0.2 || names.any((n) => _read(n).peakDb >= -2),
        isTrue,
      );
    });
  }

  test('every recipe output is covered by this test', () {
    final files = Directory('assets/audio/sfx')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((f) => f.endsWith('.wav'))
        .map((f) => f.substring(0, f.length - 4))
        .toSet();
    expect(files, {...sfxNames, ...chimeNames, ...burstNames});
  });
}
