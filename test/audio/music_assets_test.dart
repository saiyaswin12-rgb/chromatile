// Music asset guard (BUILD_PLAN §5, P5.1, §0.6 audio format; SESSIONS S26).
// The 2 ambient loops exist under assets/audio/music/ as OGG Vorbis, stereo,
// 44.1 kHz, 90–120 s, and their decoded length (the last page's granule
// position) is exactly the loop in the recipe: whole bars, so a looping player
// lands on the beat. Loudness (−16 LUFS) and the loop seam are measured on the
// decoded files by `cd tool; npm run synth` (docs/reports/P5_loudness.md).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';

const List<String> loops = ['music_menu', 'music_game'];

/// Low-passed twins (§4.5 danger state, S27): file name → the loop it shadows.
const Map<String, String> twins = {'music_game_lp': 'music_game'};

class _Ogg {
  _Ogg(this.channels, this.rate, this.lastGranule, this.serials);
  final int channels;
  final int rate;
  final int lastGranule;
  final Set<int> serials;
}

_Ogg _parse(Uint8List bytes) {
  final b = ByteData.sublistView(bytes);
  var off = 0, channels = 0, rate = 0, last = -1;
  final serials = <int>{};
  while (off + 27 <= bytes.length) {
    expect(
      String.fromCharCodes(bytes.sublist(off, off + 4)),
      'OggS',
      reason: 'page at $off',
    );
    final granule = b.getInt64(off + 6, Endian.little);
    serials.add(b.getUint32(off + 14, Endian.little));
    final segs = bytes[off + 26];
    var body = 0;
    for (var i = 0; i < segs; i++) {
      body += bytes[off + 27 + i];
    }
    final data = off + 27 + segs;
    if (off == 0) {
      // Vorbis identification header: 0x01 "vorbis" version channels rate …
      expect(bytes[data], 1);
      expect(String.fromCharCodes(bytes.sublist(data + 1, data + 7)), 'vorbis');
      channels = bytes[data + 11];
      rate = b.getUint32(data + 12, Endian.little);
    }
    if (granule >= 0) last = granule;
    off = data + body;
  }
  expect(off, bytes.length, reason: 'no trailing bytes');
  return _Ogg(channels, rate, last, serials);
}

void main() {
  for (final name in [...loops, ...twins.keys]) {
    test('$name.ogg is a stereo 44.1 kHz Vorbis loop of whole bars', () {
      final file = File('assets/audio/music/$name.ogg');
      expect(file.existsSync(), isTrue, reason: 'missing ${file.path}');
      final bytes = file.readAsBytesSync();
      expect(bytes.length, lessThan(3 * 1024 * 1024), reason: 'size budget');
      final ogg = _parse(bytes);
      expect(ogg.channels, 2);
      expect(ogg.rate, 44100);
      expect(ogg.serials.length, 1, reason: 'one logical stream');

      final recipe = jsonDecode(
        File('tool/audio/music/${twins[name] ?? name}.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final bpm = recipe['bpm'] as num;
      final bars = recipe['bars'] as num;
      final beatsPerBar = (recipe['beatsPerBar'] ?? 4) as num;
      final loopSamples = (bars * beatsPerBar * 60 / bpm * 44100).round();
      // Sample-exact length: Vorbis end trimming via the last granule position.
      expect(ogg.lastGranule, loopSamples);
      final seconds = loopSamples / 44100;
      expect(seconds, inInclusiveRange(90, 120), reason: '§5: 90–120 s');
    });
  }

  test('exactly the two §5 loops (and the danger twin) ship', () {
    final files = Directory('assets/audio/music')
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .toSet();
    expect(files, {
      for (final l in [...loops, ...twins.keys]) '$l.ogg',
    });
  });
}
