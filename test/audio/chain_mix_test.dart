// The mix of a Gem Burst chain (BUILD_PLAN §5, §0.6 objective audio checks;
// SESSIONS S27 step 6): the shipped WAVs summed at the times and levels the
// game plays them stay at or under −3 dBFS.
//
// With --dart-define=MIX_REPORT=true it also writes the cue lists to
// build/audio/mix/cues.json for tool/audio/mix.mjs, which renders the same
// mixes with the music and writes docs/reports/P5_mix.md.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:chromatile/core/engine/game_engine.dart';
import 'package:chromatile/core/engine/game_state.dart';
import 'package:chromatile/core/model/tray.dart';
import 'package:chromatile/debug/scenes/game_scenes.dart';
import 'package:chromatile/game/sound_map.dart';
import 'package:chromatile/game/vfx/event_timeline.dart';
import 'package:chromatile/services/audio/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';

const int rate = 44100;
const double limitDbfs = -3;

final Map<String, Float64List> _files = {};

Float64List samples(String asset) => _files.putIfAbsent(asset, () {
  final b = ByteData.sublistView(File(asset).readAsBytesSync());
  final n = b.getUint32(40, Endian.little) ~/ 2;
  return Float64List.fromList([
    for (var i = 0; i < n; i++) b.getInt16(44 + i * 2, Endian.little) / 32768,
  ]);
});

/// One sound of a mix: when it is heard, its file and level.
typedef Hit = ({int ms, String asset, double volume});

List<Hit> hits(GameState before, (TraySlot, int, int) move, {int place = 0}) {
  final (slot, row, col) = move;
  final (_, result) = GameEngine().place(before, slot, row, col);
  expect(result.accepted, isTrue);
  final t = EventTimeline.build(
    result,
    before: before.board,
    meterBefore: before.meter,
    pendingBefore: before.prismPending,
  );
  return [
    for (final c in SoundMap.forMove(result, t))
      (
        ms: SoundMap.realTime(t, c.start).inMilliseconds,
        asset: c.sfx.asset(c.variant ?? (c.sfx == Sfx.place ? place : 0)),
        volume: c.sfx.volume * c.gain,
      ),
  ];
}

double peakDb(List<Hit> hits) {
  var length = 0;
  for (final h in hits) {
    length = math.max(length, h.ms * rate ~/ 1000 + samples(h.asset).length);
  }
  final mix = Float64List(length);
  for (final h in hits) {
    final at = h.ms * rate ~/ 1000;
    final s = samples(h.asset);
    for (var i = 0; i < s.length; i++) {
      mix[at + i] += s[i] * h.volume;
    }
  }
  final peak = mix.fold(0.0, (m, x) => math.max(m, x.abs()));
  return 20 * math.log(peak) / math.ln10;
}

void main() {
  late final moves = <String, List<Hit>>{
    for (var p = 0; p < 3; p++)
      'chain$p': hits(gemBurstState(), gemBurstMove, place: p),
    // The same chain started by a Prism Clear at streak 5.
    'storm': hits(stormState(), gemBurstMove),
    // Every line plus the meter filling and the Prism Piece arriving.
    'prism': hits(meterChargeState(), (TraySlot.left, 2, 3)),
  };

  test('a depth-3 chain never sums above −3 dBFS', () {
    for (final MapEntry(key: name, value: list) in moves.entries) {
      final peak = peakDb(list);
      printOnFailure('$name $list');
      expect(peak, lessThanOrEqualTo(limitDbfs), reason: name);
      expect(peak, greaterThan(-12), reason: '$name is not too quiet');
    }
  });

  test('no single sound passes −3 dBFS at its level in the mix', () {
    for (final s in Sfx.values) {
      for (var i = 0; i < s.files.length; i++) {
        expect(
          peakDb([(ms: 0, asset: s.asset(i), volume: s.volume)]),
          lessThanOrEqualTo(limitDbfs),
          reason: s.files[i],
        );
      }
    }
  });

  if (const bool.fromEnvironment('MIX_REPORT')) {
    test('writes the cue lists for tool/audio/mix.mjs', () {
      File('build/audio/mix/cues.json')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode({
            'limitDbfs': limitDbfs,
            'musicMix': AudioService.musicMix,
            'momentDuck': AudioService.momentDuck,
            'mixes': {
              for (final MapEntry(:key, :value) in moves.entries)
                key: [
                  for (final h in value)
                    {'ms': h.ms, 'asset': h.asset, 'volume': h.volume},
                ],
            },
            'levels': {
              for (final s in Sfx.values)
                for (var i = 0; i < s.files.length; i++) s.asset(i): s.volume,
            },
          }),
        );
    });
  }
}
