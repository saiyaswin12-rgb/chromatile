import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/bot/bot_player.dart';
import '../../core/engine/game_state.dart';
import '../../core/engine/resolution_result.dart';
import '../../core/engine/run_stats.dart';
import '../../core/model/board_state.dart';
import '../../core/model/chroma_color.dart';
import '../../core/model/piece.dart';
import '../../core/model/piece_shape.dart';
import '../../core/model/tray.dart';
import '../../game/chromatile_game.dart';
import '../../game/vfx/event_timeline.dart';
import '../../theme/motion.dart';
import '../../ui/screens/game_screen.dart';
import '../../ui/state/game_session.dart';
import '../../ui/state/settings.dart';
import '../scene_harness.dart';

/// Scene `game_screen_layout` (S14): the real game screen (Flame game +
/// HUD overlay) on a run the heuristic bot has played [moves] moves into,
/// from the harness seed (18: a fresh 3-piece deal), so the board and tray
/// show a real mid-game.
/// With [leftHanded] (scene `game_screen_left_handed`) the HUD is mirrored.
class GameScreenLayoutScene extends StatelessWidget {
  const GameScreenLayoutScene({
    this.moves = 18,
    this.leftHanded = false,
    this.script,
    this.initial,
    super.key,
  });

  final int moves;

  /// A preset start state instead of the bot run.
  final GameState Function()? initial;
  final bool leftHanded;

  /// Runs once the game has loaded and laid out, before the capture (e.g.
  /// [dragScript]).
  final void Function(ChromatileGame game)? script;

  /// The run after [moves] heuristic-bot moves from [seed].
  static GameState botRun(int seed, int moves) {
    final bot = BotPlayer.heuristic();
    var state = bot.engine.newGame(seed: seed);
    for (var i = 0; i < moves && !state.isOver; i++) {
      final move = bot.chooseMove(state);
      if (move == null) break;
      (state, _) = bot.engine.place(state, move.slot, move.row, move.col);
    }
    return state;
  }

  @override
  Widget build(BuildContext context) {
    final start = initial?.call() ?? botRun(SceneHarness.seed, moves);
    return ProviderScope(
      overrides: [
        gameSeedProvider.overrideWithValue(SceneHarness.seed),
        gameInitialStateProvider.overrideWithValue(start),
        if (leftHanded) settingsProvider.overrideWith(_LeftHanded.new),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          final game = ref.read(chromatileGameProvider);
          SceneHarness.holdReadyUntil(
            game.whenReady.then((_) => script?.call(game)),
          );
          return const GameScreen();
        },
      ),
    );
  }
}

class _LeftHanded extends SettingsNotifier {
  @override
  Settings build() => const Settings(leftHanded: true);
}

/// When the scripted drag has settled on its anchor.
const Duration settledDragTime = Duration(milliseconds: 600);

/// Scene `drag_preview` (§9.1, S15): the bot's next (greedy) move dragged
/// from the tray toward its anchor, simulated in 1/120 s steps up to [t].
/// The pointer goes down at 0 ms, holds while the piece lifts, then
/// travels to the anchor between 60 and 380 ms (ease in-out) and stays:
/// from about 400 ms the ghost, the line preview and the lift shadow are
/// all settled. t = 0 (the plain `drag_preview` capture) means that settled
/// moment, 600 ms. Frozen scenes don't advance the drag by themselves.
void dragScript(ChromatileGame game, Duration t) {
  if (t == Duration.zero) t = settledDragTime;
  final state = game.state;
  final move = BotPlayer.greedy().chooseMove(state);
  final layout = game.layout;
  if (move == null || layout == null) return;
  final piece = state.tray[move.slot]!;
  final tray = layout.tray;
  final from = Offset(
    tray.left + tray.width / 6 * (2 * move.slot.index + 1),
    tray.center.dy,
  );
  final to = game.drag.touchForAnchor(piece.shape, move.row, move.col);
  final drag = game.drag..start(1, move.slot, from);
  const step = 1 / 120;
  final end = t.inMicroseconds / 1e6;
  for (var s = 0.0; s < end - 1e-9; s += step) {
    final k = ((s - 0.06) / 0.32).clamp(0.0, 1.0);
    drag
      ..move(1, Offset.lerp(from, to, Curves.easeInOut.transform(k))!)
      ..update(step);
  }
}

/// The `line_clear` preset (S16): an ember mono at (7, 7) completes row 7
/// (7/8 ember) and column 7 (7/8 tide), a 2-line clear with two colored
/// beams, among a few scattered blocks.
GameState lineClearState() => GameState.start(
  board: BoardState.fromAscii('''
    TA.....T
    T......T
    ...O...T
    ..OV...T
    .......T
    V....A.T
    VV..AV.T
    RRRRRRT.
  '''),
  tray: Tray(const [
    Piece(PieceShape.mono, ChromaColor.ember),
    Piece(PieceShape.o2, ChromaColor.verdant),
    Piece(PieceShape.l4C, ChromaColor.amber),
  ]),
  seed: SceneHarness.seed,
).copyWith(score: 2140, best: 5600);

/// Scene `line_clear` (§9.1 `line_clear_t120`, S16): the mono is dragged
/// onto (7, 7) and dropped; the scene shows [t] after the landing ends,
/// i.e. t ms into the line clear (shards, beams, shake), simulated in
/// 1/120 s steps.
void lineClearScript(ChromatileGame game, Duration t) {
  final drag = game.drag;
  final layout = game.layout;
  if (layout == null) return;
  final tray = layout.tray;
  final from = Offset(tray.left + tray.width / 6, tray.center.dy);
  drag
    ..start(1, TraySlot.left, from)
    ..move(1, drag.touchForAnchor(PieceShape.mono, 7, 7));
  const step = 1 / 120;
  for (var i = 0; i < 60; i++) {
    drag.update(step);
  }
  drag.end(1);
  final end = (Motion.drop + t).inMicroseconds / 1e6;
  for (var s = 0.0; s < end - 1e-9; s += step) {
    game.advance(step);
  }
}

/// A crowded board for the S17 scenes: no 3×3 hole and no run of 5 empty
/// cells, so `o3` and `i5H` fit nowhere; `i3H` fits only in row 2.
const String _crowdedBoard = '''
  RRAV.TOO
  T.RRAV.O
  OOT...AV
  VAR.TT.R
  .ROOAV..
  AVT.RR.O
  TT.OAVVA
  ROAV.TRR
''';

/// Scene `danger_state` (§9.1, §4.5): only one of the three tray pieces
/// fits, so the empty wells pulse in `danger`; the score is in the last
/// 10% before the best, so the gold chase line shows.
GameState dangerState() => GameState.start(
  board: BoardState.fromAscii(_crowdedBoard),
  tray: Tray(const [
    Piece(PieceShape.o3, ChromaColor.orchid),
    Piece(PieceShape.i5H, ChromaColor.amber),
    Piece(PieceShape.i3H, ChromaColor.tide),
  ]),
  seed: SceneHarness.seed,
).copyWith(score: 5390, best: 5600);

/// Advances [game] to [t] into the danger pulse (t = 0: its peak, 600 ms).
void dangerScript(ChromatileGame game, Duration t) {
  if (t == Duration.zero) t = Motion.dangerPulse ~/ 2;
  _advance(game, t);
}

/// The `game_over_results` preset: placing the mono at (3, 6) clears
/// nothing and leaves `o3` and `i5H`, which fit nowhere: the run ends at
/// 5,288, 312 short of the 5,600 best.
GameState gameOverState() => GameState.start(
  board: BoardState.fromAscii(_crowdedBoard),
  tray: Tray(const [
    Piece(PieceShape.o3, ChromaColor.orchid),
    Piece(PieceShape.i5H, ChromaColor.amber),
    Piece(PieceShape.mono, ChromaColor.verdant),
  ]),
  seed: SceneHarness.seed,
).copyWith(score: 5287, best: 5600);

/// When the results card has settled (risen and counted up) after the
/// last drop.
const Duration settledResultsTime = Duration(milliseconds: 3200);

/// Scene `game_over_results` (§9.1, §4.6): a run's stats, the last move,
/// then the game-over sequence [t] after that drop (t = 0: the settled
/// results card).
void gameOverScript(ChromatileGame game, Duration t) {
  if (t == Duration.zero) t = settledResultsTime;
  game
    ..stats = const RunStats(
      placements: 86,
      lines: 41,
      prismLines: 2,
      nearMisses: 6,
      gemsFused: 4,
      gemsBurst: 3,
      bestStreak: 5,
    )
    ..place(TraySlot.right, 3, 6);
  _advance(game, t);
}

void _advance(ChromatileGame game, Duration t) {
  const step = 1 / 120;
  final end = t.inMicroseconds / 1e6;
  for (var s = 0.0; s < end - 1e-9; s += step) {
    game.advance(step);
  }
}

/// The `drop_squash` preset: the tray's last piece (an `l4C`) over a
/// sparse board; dropping it at (3, 3) clears nothing, so the cells squash
/// and a new tray pops in.
GameState dropState() => GameState.start(
  board: BoardState.fromAscii('''
    ........
    ........
    .....AA.
    ........
    ........
    .TT.....
    .TO.....
    ........
  '''),
  tray: Tray(const [null, Piece(PieceShape.l4C, ChromaColor.verdant), null]),
  seed: SceneHarness.seed,
).copyWith(score: 860, best: 5600);

/// Scene `drop_squash` (S18 feel strip, §4.1): the piece is dragged onto
/// (3, 3), settles, and is released; the scene shows [t] after the release
/// (0–120 ms landing, then the squash ripple and the deal pop-in).
void dropScript(ChromatileGame game, Duration t) {
  final drag = game.drag;
  final layout = game.layout;
  if (layout == null) return;
  final tray = layout.tray;
  drag
    ..start(1, TraySlot.middle, Offset(tray.center.dx, tray.center.dy))
    ..move(1, drag.touchForAnchor(PieceShape.l4C, 3, 3));
  for (var i = 0; i < 60; i++) {
    drag.update(1 / 120);
  }
  drag.end(1);
  _advance(game, t);
}

/// Drags tray [slot]'s [shape] from its slot onto anchor ([row], [col]),
/// lets it settle, and releases it (the move is committed; landing runs
/// `Motion.drop` from here).
void _dragAndDrop(
  ChromatileGame game,
  TraySlot slot,
  PieceShape shape,
  int row,
  int col,
) {
  final drag = game.drag;
  final layout = game.layout;
  if (layout == null) return;
  final tray = layout.tray;
  drag
    ..start(
      1,
      slot,
      Offset(tray.left + tray.width / 6 * (2 * slot.index + 1), tray.center.dy),
    )
    ..move(1, drag.touchForAnchor(shape, row, col));
  for (var i = 0; i < 60; i++) {
    drag.update(1 / 120);
  }
  drag.end(1);
}

/// The `gem_fusion` preset (S19): two verdant blocks at (3, 3) and (3, 4);
/// a verdant domino dropped under them at (4, 3) joins a second placement
/// to them, so the 2×2 fuses into a Gem (§2.4 step 4) and clears nothing.
/// An orchid Gem already sits on the board for comparison.
GameState gemFusionState() => GameState.start(
  board: BoardState.fromAscii('''
    TA....OO
    T..RR..O
    .A.....A
    ..RVV.T.
    oo....TT
    oo.A....
    V...TA..
    VVR..RAA
  '''),
  tray: Tray(const [
    Piece(PieceShape.dominoH, ChromaColor.verdant),
    Piece(PieceShape.t4A, ChromaColor.amber),
    Piece(PieceShape.mono, ChromaColor.tide),
  ]),
  seed: SceneHarness.seed,
).copyWith(score: 1860, best: 5600);

/// Scene `gem_fusion` (§9.1 `gem_fusion_t140`, §4.3): the domino is
/// dropped at (4, 3); the scene shows [t] after the landing ends, i.e. t ms
/// into the fusion (0–100 ms slide; from 100 ms the flash, the crystal pop
/// and the ring), simulated in 1/120 s steps.
void gemFusionScript(ChromatileGame game, Duration t) {
  _dragAndDrop(game, TraySlot.left, PieceShape.dominoH, 4, 3);
  _advance(game, Motion.drop + t);
}

/// The `prism_clear` preset (S19): row 4 is all tide except (4, 3); a tide
/// `i3V` dropped at (2, 3) fills it, a Prism line (§2.4 step 5).
GameState prismClearState() => GameState.start(
  board: BoardState.fromAscii('''
    .A....O.
    .RR...O.
    ......V.
    OO..A.R.
    TTT.TTTT
    .V...AA.
    .VV.R...
    A...RR.T
  '''),
  tray: Tray(const [
    Piece(PieceShape.i3V, ChromaColor.tide),
    Piece(PieceShape.o2, ChromaColor.ember),
    Piece(PieceShape.l4C, ChromaColor.amber),
  ]),
  seed: SceneHarness.seed,
).copyWith(score: 3120, best: 5600);

/// Scene `prism_clear` (§9.1 `prism_clear_t150`, §4.3): the `i3V` is
/// dropped at (2, 3); the scene shows [t] after the 70 ms hitstop ends,
/// i.e. t ms of game time into the Prism Clear (the 260 ms spectral beam,
/// rainbow shards, the sky tint and "PRISM ×4").
void prismClearScript(ChromatileGame game, Duration t) {
  _dragAndDrop(game, TraySlot.left, PieceShape.i3V, 2, 3);
  _advance(game, Motion.drop + Motion.prismHitstop + t);
}

/// The `gem_burst` preset (S20): an amber `i3H` dropped at (6, 3) fills
/// row 6, which holds the orchid Gem A (5, 0); A bursts (wave 1: rows 5–6,
/// columns 0–1) and hits the verdant Gem B (1, 1) in column 1; B bursts
/// (wave 2: rows 1–2, columns 1–2) and hits the tide Gem C (2, 5) in row
/// 2; C bursts (wave 3: rows 2–3, columns 5–6). A scripted depth-3 chain.
GameState gemBurstState() => GameState.start(
  board: BoardState.fromAscii('''
    TA.VR.AO
    .vvO.T.A
    .vvR.ttV
    O.TA.ttR
    AR..V.T.
    ooVT.RA.
    ooR...TV
    T.AVRR.A
  '''),
  tray: Tray(const [
    Piece(PieceShape.i3H, ChromaColor.amber),
    Piece(PieceShape.o2, ChromaColor.ember),
    Piece(PieceShape.l4C, ChromaColor.tide),
  ]),
  seed: SceneHarness.seed,
).copyWith(score: 4210, best: 5600);

/// The `gem_burst` move: tray slot, anchor row and column.
const (TraySlot, int, int) gemBurstMove = (TraySlot.left, 6, 3);

/// Scene `gem_burst` (§9.1 `gem_burst_t200`, §4.3): the `i3H` is dragged
/// onto (6, 3) and dropped; the scene shows [t] of real time after the
/// first burst's 50 ms freeze ends (later waves freeze again on the way:
/// wave 2 at 80 ms of game time for 60 ms, wave 3 80 ms later for 70 ms;
/// S24b), simulated in 1/120 s steps. `gem_burst_t200` shows wave 2 with
/// its "CHAIN ×2", `gem_burst_t320` wave 3 with "CHAIN ×3".
void gemBurstScript(ChromatileGame game, Duration t) {
  ResolutionResult? result;
  final sub = game.results.listen((r) => result = r);
  final (slot, row, col) = gemBurstMove;
  _dragAndDrop(game, slot, PieceShape.i3H, row, col);
  sub.cancel();
  final r = result;
  if (r == null) return;
  final first = EventTimeline.build(r).bursts.first;
  _advance(game, first.start + first.hitstop + t);
}

/// The `storm_bench` preset (S24 step 3, §4.9): the [gemBurstState] board
/// with row 6 orchid except the gap, an orchid `i3H` in the left slot and
/// streak 4 (the ember rim fire burning). Dropping it at [gemBurstMove]
/// completes row 6 as a **Prism line** through the orchid gem, which starts
/// the same depth-3 chain (orchid → verdant → tide) and raises the streak
/// to 5: a Prism Clear, a 3-depth chain and the streak fire at once.
GameState stormState() => gemBurstState().copyWith(
  board: BoardState.fromAscii('''
    TA.VR.AO
    .vvO.T.A
    .vvR.ttV
    O.TA.ttR
    AR..V.T.
    ooVT.RA.
    ooO...OO
    T.AVRR.A
  '''),
  tray: Tray(const [
    Piece(PieceShape.i3H, ChromaColor.orchid),
    Piece(PieceShape.o2, ChromaColor.ember),
    Piece(PieceShape.l4C, ChromaColor.tide),
  ]),
  streak: 4,
);

// ── S21: the Prism loop ───────────────────────────────────────────────────

/// Real (frame) time at which timeline [tl] reaches its time [t]: every
/// hitstop that starts before [t] freezes the timeline while real time
/// runs on (single freezes only: enough for the Prism scenes).
Duration _realTime(EventTimeline tl, Duration t) {
  var real = t;
  for (final h in tl.hitstops) {
    if (h.start < t) real += h.length;
  }
  return real;
}

/// Scene `meter_full` (S21, §4.3, §6.2): a mid-game run whose Prism Meter
/// is full: the 3 facets lit and the arc glowing while the Prism Piece
/// waits for the next deal ([t]: the breathing glow's moment).
GameState meterFullState() => GameScreenLayoutScene.botRun(
  SceneHarness.seed,
  18,
).copyWith(meter: 0, prismPending: true);

/// The `meter_charge` preset (S21): the `prism_clear` board with the
/// Prism Meter at 2 and only the tide `i3V` left in the tray. Dropping it
/// at (2, 3) completes the Prism line in row 4, whose spark fills the 3rd
/// facet; the tray is then empty, so the meter discharges into the new
/// deal's 3rd slot and the Prism Piece arrives: the whole charge loop in
/// one move.
GameState meterChargeState() => prismClearState().copyWith(
  tray: Tray(const [Piece(PieceShape.i3V, ChromaColor.tide), null, null]),
  meter: 2,
);

void _meterChargeMove(ChromatileGame game) =>
    _dragAndDrop(game, TraySlot.left, PieceShape.i3V, 2, 3);

/// Scene `meter_charge` (S21): [t] of real time after the drop of
/// [meterChargeState]'s move (the landing, the 50 ms Prism freeze, the
/// spark's flight, the fill and ping, the discharge, the arrival; S24b
/// timings: `meter_charge_t600` is the spark reaching the 3rd facet).
void meterChargeScript(ChromatileGame game, Duration t) {
  _meterChargeMove(game);
  _advance(game, t);
}

/// Scene `prism_piece_arrival` (§9.1 `prism_piece_arrival_t300`, §4.3):
/// the same move as `meter_charge`, shown [t] into the Prism Piece's
/// arrival in the tray (the slot's light burst, the turning descent, the
/// rainbow dust; 400 ms since S24b, so `prism_piece_arrival_t200` is its
/// middle).
void prismArrivalScript(ChromatileGame game, Duration t) {
  _meterChargeMove(game);
  final tl = game.lastTimeline;
  if (tl == null || tl.arrivals.isEmpty) return;
  _advance(game, _realTime(tl, tl.arrivals.first.start + t));
}

/// The `prism_recolor` preset (S21, §2.6): row 4 reads
/// ember-tide-amber-·-verdant-tide-orchid-tide; tide is the majority, so
/// the Prism Piece dropped into the gap at (4, 3) turns the row tide (the
/// wave runs outward 30 ms per cell, S24b) and completes a Prism line.
GameState prismRecolorState() => GameState.start(
  board: BoardState.fromAscii('''
    .A....O.
    .RR...O.
    ......V.
    OO..A.R.
    RTA.VTOT
    .V...AA.
    .VV.R...
    A...RR.T
  '''),
  tray: Tray(const [
    Piece(PieceShape.o2, ChromaColor.ember),
    Piece(PieceShape.l4C, ChromaColor.amber),
    Piece.prism(),
  ]),
  seed: SceneHarness.seed,
).copyWith(score: 3480, best: 5600);

/// Scene `prism_recolor` (§9.1 `prism_recolor_t120`): the Prism Piece is
/// dropped at (4, 3); the scene shows [t] after its landing ends, i.e. t
/// ms into the recolor wave (then the Prism Clear of row 4).
void prismRecolorScript(ChromatileGame game, Duration t) {
  _dragAndDrop(game, TraySlot.right, PieceShape.mono, 4, 3);
  final tl = game.lastTimeline;
  if (tl == null) return;
  _advance(game, _realTime(tl, Motion.drop + t));
}

/// The `pristine` preset (S21, §2.5): only column 7 (rows 0–6) and row 7
/// (columns 0–6) hold blocks, in mixed colors; an orchid mono at (7, 7)
/// clears both lines and leaves the board empty: Pristine.
GameState pristineState() => GameState.start(
  board: BoardState.fromAscii('''
    .......V
    .......T
    .......O
    .......R
    .......A
    .......T
    .......V
    RAVTORA.
  '''),
  tray: Tray(const [
    Piece(PieceShape.o2, ChromaColor.ember),
    Piece(PieceShape.mono, ChromaColor.orchid),
    Piece(PieceShape.l4C, ChromaColor.amber),
  ]),
  seed: SceneHarness.seed,
).copyWith(score: 4620, best: 5600);

/// Scene `pristine` (§9.1 `pristine_t600`, §4.3): the mono is dropped at
/// (7, 7); the scene shows [t] after Pristine begins (the last cell has
/// left): the gold flash, the slow shockwave, "PRISTINE" (1.2 s).
void pristineScript(ChromatileGame game, Duration t) {
  _dragAndDrop(game, TraySlot.middle, PieceShape.mono, 7, 7);
  final tl = game.lastTimeline;
  if (tl == null || tl.pristines.isEmpty) return;
  _advance(game, _realTime(tl, tl.pristines.first.start + t));
}

// ── S22: the streak ───────────────────────────────────────────────────────

/// How long after the streak changes the `combo_streak<N>` scenes show
/// the move: the badge has punched in and settled, the rim and the sky
/// have warmed, and the clear's shards are still in the air.
const Duration comboSettled = Duration(milliseconds: 480);

/// The `combo_streak<N>` preset (S22, §4.4): the `line_clear` board with a
/// streak of [streak] − 1 and no miss; the ember mono dropped at (7, 7)
/// clears 2 lines and raises the streak to [streak].
GameState comboState(int streak) =>
    lineClearState().copyWith(streak: streak - 1, miss: 0);

/// Scenes `combo_streak<N>` (§9.1 `combo_streak5`) and `combo_punch<N>`
/// (motion strips): the 2-line clear that makes the streak [streak]
/// (`comboState`), shown [t] after the streak changes (plus
/// [comboSettled] when [settled]).
void comboScript(ChromatileGame game, Duration t, {bool settled = true}) {
  _dragAndDrop(game, TraySlot.left, PieceShape.mono, 7, 7);
  final tl = game.lastTimeline;
  final cue = tl?.streak;
  if (tl == null || cue == null) return;
  _advance(
    game,
    _realTime(tl, cue.start + t + (settled ? comboSettled : Duration.zero)),
  );
}

/// The `streak_break` preset (S22, §2.7, §4.4): the `line_clear` board on
/// a streak of 5 that already missed once; the ember mono dropped at
/// (0, 4) clears nothing, so the streak breaks.
GameState streakBreakState() => lineClearState().copyWith(streak: 5, miss: 1);

/// Scene `streak_break` (§9.1 `streak_break_t300`): [t] after the streak
/// breaks (as the piece lands): the rim cooling over 600 ms, the badge
/// cracking and falling apart.
void streakBreakScript(ChromatileGame game, Duration t) {
  _dragAndDrop(game, TraySlot.left, PieceShape.mono, 0, 4);
  final tl = game.lastTimeline;
  final cue = tl?.streak;
  if (tl == null || cue == null) return;
  _advance(game, _realTime(tl, cue.start + t));
}
