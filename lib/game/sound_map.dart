import 'package:flutter/foundation.dart' show immutable;

import '../core/engine/game_event.dart';
import '../core/engine/resolution_result.dart';
import '../services/audio/sfx.dart';
import '../theme/motion.dart';
import 'game_over_sequence.dart';
import 'vfx/event_timeline.dart';

/// [sfx] sounds at timeline time [start].
@immutable
final class SoundCue {
  const SoundCue(this.start, this.sfx, {this.variant, this.gain = 1});

  final Duration start;
  final Sfx sfx;

  /// The file to play: the chime's note, the burst's wave (null: the
  /// service picks).
  final int? variant;

  /// Scales the sound's own level for this use.
  final double gain;

  @override
  bool operator ==(Object other) =>
      other is SoundCue &&
      other.start == start &&
      other.sfx == sfx &&
      other.variant == variant &&
      other.gain == gain;

  @override
  int get hashCode => Object.hash(start, sfx, variant, gain);

  @override
  String toString() =>
      'SoundCue(${start.inMilliseconds} ms ${sfx.name}'
      '${variant == null ? '' : ' #$variant'} ×$gain)';
}

/// Which sound every [GameEvent] makes and when (BUILD_PLAN §5, P5.3): the
/// sounds start with the effects of the move's [EventTimeline].
abstract final class SoundMap {
  /// A 1-line clear under its combo note stays in the background.
  static const double clearUnderPrism = 0.6;
  static const double recolorGain = 0.45;
  static const double breakGain = 0.35;
  static const double dealGain = 0.4;

  /// The notes of a recolor wave (C6 D6 E6) and of a lost streak (E5 C5),
  /// as chime variants, and the time between them.
  static const List<int> recolorNotes = [5, 6, 7];
  static const List<int> breakNotes = [2, 0];
  static const Duration recolorNoteGap = Duration(milliseconds: 60);
  static const Duration breakNoteGap = Duration(milliseconds: 140);

  /// The sounds of a move, in start order.
  static List<SoundCue> forMove(ResolutionResult result, EventTimeline t) {
    // Two events that sound alike at the same moment sound once.
    final cues = <SoundCue>{for (final e in result.events) ...forEvent(e, t)}
        .toList();
    return cues..sort((a, b) => a.start.compareTo(b.start));
  }

  /// The sounds of event [e] in timeline [t]. The switch is exhaustive: a
  /// new event type doesn't compile until it has a sound.
  static List<SoundCue> forEvent(GameEvent e, EventTimeline t) => switch (e) {
    Placed() => const [SoundCue(Motion.drop, Sfx.place)],
    Recolored() => _notes(
      recolorNotes,
      t.recolor?.start ?? Motion.drop,
      recolorNoteGap,
      recolorGain,
    ),
    Fused() => [
      for (final f in t.fusions)
        if (f.gemId == e.gemId) SoundCue(f.popStart, Sfx.fuse),
    ],
    LinesCleared() => [
      SoundCue(
        t.resolveStart,
        Sfx.clearFor(e.lines.length),
        gain: e.prismLines.isEmpty ? 1 : clearUnderPrism,
      ),
      if (e.prismLines.isNotEmpty) SoundCue(t.resolveStart, Sfx.prism),
    ],
    GemBurst() => [
      for (final b in t.bursts)
        if (b.gemId == e.gemId)
          SoundCue(b.start, Sfx.burst, variant: Sfx.burstFor(b.depth)),
    ],
    // Points are heard through what scored them; the empty board has its
    // own sound.
    Scored() => [for (final p in t.pristines) SoundCue(p.start, Sfx.pristine)],
    // §5: each streak level plays one pentatonic step higher.
    StreakChanged() when e.to > e.from => [
      SoundCue(
        t.streak?.start ?? t.resolveStart,
        Sfx.chime,
        variant: Sfx.chimeFor(e.to),
      ),
    ],
    StreakChanged() when e.broken => _notes(
      breakNotes,
      t.streak?.start ?? t.resolveStart,
      breakNoteGap,
      breakGain,
    ),
    StreakChanged() => const [],
    MeterChanged() => [
      for (final s in t.meter?.sparks ?? const <SparkCue>[])
        SoundCue(s.arrive, Sfx.meter),
    ],
    Dealt() => [
      if (t.deals.isNotEmpty) deal(t.deals.first.start),
      for (final a in t.arrivals) SoundCue(a.start, Sfx.prismArrive),
    ],
    GameOver() => [
      SoundCue(
        (t.clearEnd > Motion.drop ? t.clearEnd : Motion.drop) +
            GameOverSequence.beat,
        Sfx.gameOver,
      ),
    ],
  };

  /// Fresh pieces popping into the tray at [start]: one soft tick between
  /// the first two, clear of the landing.
  static SoundCue deal(Duration start) =>
      SoundCue(start + Motion.dealStagger, Sfx.pickup, gain: dealGain);

  /// The run passing its best score.
  static const SoundCue newBest = SoundCue(Motion.drop, Sfx.newBest);

  static List<SoundCue> _notes(
    List<int> notes,
    Duration start,
    Duration gap,
    double gain,
  ) => [
    for (final (i, n) in notes.indexed)
      SoundCue(start + gap * i, Sfx.chime, variant: n, gain: gain),
  ];

  /// When a cue at timeline time [start] is heard: every freeze up to and
  /// including that moment comes first (a cue on a hitstop fires after it).
  static Duration realTime(EventTimeline t, Duration start) {
    var real = start;
    for (final h in t.hitstops) {
      if (h.start <= start) real += h.length;
    }
    return real;
  }
}
