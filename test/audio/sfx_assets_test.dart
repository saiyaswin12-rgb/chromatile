// SFX asset guard (BUILD_PLAN §5, P5.1, §0.6 audio format; SESSIONS S25).
// Every §5 sound and the 10 pentatonic combo chimes exist under
// assets/audio/sfx/ as 44.1 kHz 16-bit mono PCM WAV, without clipping and
// without a click at either end. The files come from tool/audio/synth.mjs;
// `cd tool; node audio/synth.mjs --check` proves they match their recipes.
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';

/// The §5 SFX list (`place` has 3 variations).
const List<String> sfxNames = [
  'pickup', 'place_1', 'place_2', 'place_3', 'invalid', //
  'clear1', 'clear2', 'clear3', 'clear4', 'prism', 'fuse', 'burst', 'meter',
  'prismArrive', 'pristine', 'newBest', 'gameOver', 'uiTap', 'uiBack',
  'purchase',
];

/// C major pentatonic (C D E G A) over 2 octaves, low to high (§5 musical combo).
const List<String> chimeNames = [
  'chime_c5', 'chime_d5', 'chime_e5', 'chime_g5', 'chime_a5', //
  'chime_c6', 'chime_d6', 'chime_e6', 'chime_g6', 'chime_a6',
];

void main() {
  for (final name in [...sfxNames, ...chimeNames]) {
    test('$name.wav is a clean 44.1 kHz 16-bit mono WAV', () {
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
      expect(n, greaterThan(44100 ~/ 20), reason: 'at least 50 ms');
      var peak = 0;
      for (var i = 0; i < n; i++) {
        final v = b.getInt16(44 + i * 2, Endian.little).abs();
        if (v > peak) peak = v;
      }
      // Peak-normalized to −1 dBFS (29,204) by the synth: never clipping.
      expect(peak, lessThan(30000));
      expect(peak, greaterThan(20000));
      // Faded at both ends: no click when the sound starts or is cut.
      expect(b.getInt16(44, Endian.little).abs(), lessThan(64));
      expect(b.getInt16(44 + (n - 1) * 2, Endian.little).abs(), lessThan(64));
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
    expect(files, {...sfxNames, ...chimeNames});
  });
}
