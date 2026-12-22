/// Every sound of the game (BUILD_PLAN §5) with its files, its level in the
/// mix and its polyphony limit. The files are loudness-normalized (S26);
/// [volume] sets how loud each sound sits in play, so this enum is the one
/// place to retune the mix (D062). The levels leave headroom: the sounds of
/// a depth-3 chain sum to at most −3 dBFS (`test/audio/chain_mix_test.dart`).
enum Sfx {
  pickup(['pickup'], volume: 0.34, voices: 2),

  /// 3 random variations (§5).
  place(['place_1', 'place_2', 'place_3'], volume: 0.44, voices: 2),
  invalid(['invalid'], volume: 0.34, voices: 1),
  clear1(['clear1'], volume: 0.2, voices: 2),
  clear2(['clear2'], volume: 0.22, voices: 2),
  clear3(['clear3'], volume: 0.26, voices: 2),
  clear4(['clear4'], volume: 0.3, voices: 1),
  prism(['prism'], volume: 0.3, voices: 1, ducks: true),
  fuse(['fuse'], volume: 0.28, voices: 2),

  /// One file per chain wave, +2 semitones each (§4.3).
  burst(
    ['burst', 'burst_2', 'burst_3', 'burst_4', 'burst_5'],
    volume: 0.3,
    voices: 1,
    ducks: true,
  ),
  meter(['meter'], volume: 0.2, voices: 2),
  prismArrive(['prismArrive'], volume: 0.32, voices: 1),
  pristine(['pristine'], volume: 0.42, voices: 1, ducks: true),
  newBest(['newBest'], volume: 0.34, voices: 1, ducks: true),
  gameOver(['gameOver'], volume: 0.4, voices: 1, ducks: true),
  uiTap(['uiTap'], volume: 0.6, voices: 2),
  uiBack(['uiBack'], volume: 0.6, voices: 1),
  purchase(['purchase'], volume: 0.4, voices: 1),

  /// The combo melody: C major pentatonic over 2 octaves, low to high.
  chime(
    [
      'chime_c5', 'chime_d5', 'chime_e5', 'chime_g5', 'chime_a5', //
      'chime_c6', 'chime_d6', 'chime_e6', 'chime_g6', 'chime_a6',
    ],
    volume: 0.3,
    voices: 2,
  );

  const Sfx(
    this.files, {
    required this.volume,
    required this.voices,
    this.ducks = false,
  });

  /// File names (without folder and extension), by variant.
  final List<String> files;

  /// Linear level in the mix, 0–1.
  final double volume;

  /// How many copies of one file may sound at once; one more cuts the
  /// oldest.
  final int voices;

  /// Big moments dip the music for a moment.
  final bool ducks;

  /// The asset path of [variant].
  String asset(int variant) => 'assets/audio/sfx/${files[variant]}.wav';

  /// The `clear` sound for [lines] cleared lines (1–4+).
  static Sfx clearFor(int lines) => switch (lines) {
    <= 1 => clear1,
    2 => clear2,
    3 => clear3,
    _ => clear4,
  };

  /// The [chime] variant for streak level [streak]: level 1 plays C5 and
  /// each level is one pentatonic step higher (C D E G A C' D' …, §5); past
  /// the 10th it stays on the top note.
  static int chimeFor(int streak) =>
      (streak - 1).clamp(0, chime.files.length - 1);

  /// The [burst] variant for chain wave [depth] (1 = first): each wave is 2
  /// semitones higher; wave 5 and later share the last file.
  static int burstFor(int depth) =>
      (depth - 1).clamp(0, burst.files.length - 1);
}

/// The ambient loops (§5).
enum MusicTrack {
  menu('music_menu'),

  /// Has a low-passed twin for the danger state (§4.5).
  game('music_game', low: 'music_game_low');

  const MusicTrack(this.file, {this.low});

  final String file;
  final String? low;

  String get asset => 'assets/audio/music/$file.ogg';
  String? get lowAsset => low == null ? null : 'assets/audio/music/$low.ogg';
}
