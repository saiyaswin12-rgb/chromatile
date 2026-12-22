import 'dart:async';
import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

import '../core/config/game_config.dart';
import '../core/engine/game_engine.dart';
import '../core/engine/game_state.dart';
import '../core/engine/resolution_result.dart';
import '../core/engine/run_stats.dart';
import '../core/model/board_state.dart';
import '../core/model/tray.dart';
import '../debug/scene_harness.dart';
import '../services/audio/audio_service.dart';
import '../services/haptics_service.dart';
import '../theme/motion.dart';
import '../theme/skins/candy_glass.dart';
import '../theme/skins/skin_atlas.dart';
import '../theme/tokens.dart';
import 'board/board_component.dart';
import 'drag_controller.dart';
import 'drag_layer.dart';
import 'game_layout.dart';
import 'game_over_sequence.dart';
import 'meter/prism_meter_component.dart';
import 'score_ticker.dart';
import 'sound_map.dart';
import 'streak/combo_badge.dart';
import 'streak/streak_display.dart';
import 'tray/tray_component.dart';
import 'vfx/event_player.dart';
import 'vfx/event_timeline.dart';
import 'vfx/particles.dart';
import 'vfx/ripple.dart';
import 'vfx/vfx_layer.dart';
import 'vfx/vfx_warm_up.dart';
import 'vfx/sky/sky_component.dart';

/// The Classic game (BUILD_PLAN §8.4, P3.1): holds the immutable
/// [GameState], plays moves through the [GameEngine], and publishes each
/// move's [ResolutionResult] on [results] (and the state that follows it
/// on [states]). Rendering never decides rules: [BoardComponent] and
/// [TrayComponent] draw whatever [state] says.
///
/// The screen widget hands it the [GameScreenLayout] and device pixel
/// ratio ([applyLayout]); the HUD is a Flutter overlay above it.
class ChromatileGame extends FlameGame {
  ChromatileGame({
    required int seed,
    GameEngine? engine,
    int best = 0,
    GameState? initial,
    HapticsService? haptics,
    AudioService? audio,
  }) : engine = engine ?? GameEngine(),
       haptics = haptics ?? HapticsService(),
       audio = audio ?? AudioService.silent(),
       particles = ParticleSystem(seed: seed),
       _seed = seed {
    _state = initial ?? this.engine.newGame(seed: seed, best: best);
    streak.jump(_state.streak);
    ticker = ScoreTicker(_state.score);
    _runBest = _state.best;
    danger.addListener(() => this.audio.setDanger(danger.value));
    _updateDanger();
    if (_state.isOver) gameOver.start(_state.board);
    drag
      ..onPickup = (() {
        this.haptics.play(HapticKind.selection);
        this.audio.play(Sfx.pickup);
      })
      ..onInvalidDrop = (() => this.audio.play(Sfx.invalid))
      ..isDropLocked = (() => player.isLocked);
    player.onStreak = (cue) => streak.change(cue.to);
  }

  final GameEngine engine;

  /// Drag and drop of tray pieces (S15).
  late final DragController drag = DragController(this);

  /// §4.8 haptics; the screen sets `enabled` from Settings.
  final HapticsService haptics;

  /// §5 sounds and music; the screen sets the volumes from Settings.
  final AudioService audio;

  /// The one pooled particle system (§4.9).
  final ParticleSystem particles;

  /// Plays each move's VFX timeline (S16).
  late final EventPlayer player = EventPlayer(
    particles: particles,
    layout: () => _layout,
    haptics: haptics,
    audio: audio,
  );

  /// The streak's rim light, ember fire, sky warmth and combo badge
  /// (§4.4, S22), on the game clock.
  final StreakDisplay streak = StreakDisplay();

  /// The HUD score's count-up (§4.5), on the game clock.
  late final ScoreTicker ticker;

  /// The run's counters for the results card (§6.4). Settable so a
  /// resumed run (S31) and scenes can restore them.
  RunStats stats = const RunStats();

  /// The §4.6 game-over sequence and the results card's timing.
  final GameOverSequence gameOver = GameOverSequence();

  /// §4.5 danger state: fewer than 2 tray pieces fit; it also filters the
  /// music.
  final ValueNotifier<bool> danger = ValueNotifier(false);

  // The best score when the run started: passing it is the NEW BEST.
  int _runBest = 0;
  bool _newBestShown = false;
  Duration _dangerTime = Duration.zero;

  /// The best score this run has to beat.
  int get runBest => _runBest;

  /// True once this run has passed [runBest] (it then shows NEW BEST).
  bool get isNewBest => _runBest > 0 && _state.score > _runBest;

  int _seed;
  late GameState _state;
  GameScreenLayout? _layout;
  double _dpr = 1;

  /// Colorblind glyphs on the board blocks (Settings, set by the screen).
  bool glyphs = false;

  final _results = StreamController<ResolutionResult>.broadcast(sync: true);
  final _states = StreamController<GameState>.broadcast(sync: true);
  final Completer<void> _ready = Completer<void>();

  /// Sky, board, tray and effects (everything but the dragged piece).
  late final GameLayer gameLayer;

  /// The current state.
  GameState get state => _state;

  /// Every accepted or rejected move's result, in order.
  Stream<ResolutionResult> get results => _results.stream;

  /// The state after every accepted move and every restart.
  Stream<GameState> get states => _states.stream;

  /// The current screen layout (null until the widget has laid out).
  GameScreenLayout? get layout => _layout;

  /// Device pixel ratio, for atlas sizes.
  double get dpr => _dpr;

  /// Completes when the sky, board and tray are loaded and laid out (the
  /// scene harness waits on it).
  Future<void> get whenReady => _ready.future;

  @override
  Future<void> onLoad() async {
    await Future.wait([for (final load in SceneHarness.preloads) load()]);
    // The game layer goes through the Gem Burst ripple post-process (§4.3);
    // the dragged piece stays above it, undistorted.
    await add(
      gameLayer = GameLayer(
        children: [
          SkyComponent(),
          BoardComponent(),
          PrismMeterComponent(),
          ComboBadgeComponent(),
          TrayComponent(),
          VfxLayer(),
        ],
      ),
    );
    await add(DragLayer());
    _prebake();
    ParticleSystem.dot();
    // The first tray pops in (a frozen scene shows it at rest).
    if (!SceneClock.isFrozen) {
      player.play(
        EventTimeline.deal(_state.tray.pieces.length),
        sounds: [SoundMap.deal(Duration.zero)],
      );
    }
    if (_layout != null && !_ready.isCompleted) _ready.complete();
  }

  /// Sets the screen layout and pixel ratio; components follow on their
  /// next update.
  void applyLayout(GameScreenLayout layout, double dpr) {
    final changed = layout != _layout || dpr != _dpr;
    _layout = layout;
    _dpr = dpr;
    if (changed) {
      for (final c in descendants().whereType<GameLayoutListener>()) {
        c.onLayout();
      }
      if (isLoaded) _prebake();
    }
    if (isLoaded && !_ready.isCompleted) _ready.complete();
  }

  // Bakes the board- and tray-size atlases now, during loading or a layout
  // change, instead of on the first frame that draws a block.
  void _prebake() {
    final l = _layout;
    if (l == null) return;
    const skin = CandyGlass();
    SkinAtlasCache.instance.get(skin, (l.cell * _dpr).round());
    SkinAtlasCache.instance.get(skin, (l.trayCell * _dpr).round());
    VfxWarmUp.run(l, _dpr);
  }

  /// The timeline of the last accepted move (scenes, tests).
  EventTimeline? lastTimeline;

  /// Plays [slot] at ([row], [col]) (the piece's top-left); returns the
  /// engine's result. Rejected moves leave [state] unchanged.
  ResolutionResult place(TraySlot slot, int row, int col) {
    final before = _state;
    final (next, result) = engine.place(_state, slot, row, col);
    _results.add(result);
    if (result.accepted) {
      _state = next;
      stats = stats.add(result);
      final timeline = EventTimeline.build(
        result,
        before: before.board,
        prismFactor: engine.config.purityFactorFor(GameConfig.boardSize),
        meterBefore: before.meter,
        pendingBefore: before.prismPending,
        bigClearLines: engine.config.bigClearLines,
      );
      player.play(timeline, sounds: SoundMap.forMove(result, timeline));
      lastTimeline = timeline;
      // The score counts up as the move resolves (after the landing, or a
      // Prism Piece's recolor wave).
      ticker.countTo(next.score, delay: timeline.resolveStart);
      if (!_newBestShown && isNewBest) {
        _newBestShown = true;
        player.play(EventTimeline.newBest(), sounds: [SoundMap.newBest]);
      }
      _updateDanger();
      if (result.isGameOver) {
        // The sequence waits for the last cleared cell to fade (the drop
        // lock ends earlier since S24b).
        final settle = timeline.clearEnd > Motion.drop
            ? timeline.clearEnd
            : Motion.drop;
        gameOver.start(next.board, delay: settle);
      }
      _states.add(next);
    }
    return result;
  }

  /// Starts a new Classic run, keeping the best score.
  void restart({int? seed}) {
    _seed = seed ?? _seed + 1;
    restartFrom(engine.newGame(seed: _seed, best: _state.best));
  }

  /// Starts over from [initial] (a new run, or a preset: benchmarks).
  void restartFrom(GameState initial) {
    drag.cancel(instant: true);
    _state = initial;
    engine.clearUndo();
    stats = const RunStats();
    _runBest = _state.best;
    _newBestShown = false;
    ticker.jump(_state.score);
    gameOver.reset();
    streak.jump(_state.streak);
    _updateDanger();
    player
      ..clear()
      ..play(
        EventTimeline.deal(_state.tray.pieces.length),
        sounds: [SoundMap.deal(Duration.zero)],
      );
    _states.add(_state);
  }

  /// The board to draw: the board before the last move while its piece is
  /// still landing, otherwise the state's.
  BoardState get displayBoard => drag.boardOverride ?? _state.board;

  /// Advances the drag and the effects by [dt] seconds (scene scripts call
  /// it directly; frozen scenes don't advance by themselves).
  ///
  /// A hitstop (§4.3) freezes game time: the effects, the score count-up
  /// and the game-over sequence stand still while the drag, the sky and
  /// the particles keep running.
  void advance(double dt) {
    drag.update(dt);
    final gameDt = player.update(dt);
    ticker.update(gameDt);
    streak.update(gameDt);
    gameOver.update(gameDt);
    if (danger.value) {
      _dangerTime += Duration(microseconds: (dt * 1e6).round());
    }
    _sky ??= descendants().whereType<SkyComponent>().firstOrNull;
    final sky = _sky;
    if (sky != null) {
      final (color, strength) = player.skyTint;
      sky.params = sky.params.copyWith(
        tint: color == null ? null : Tokens.swatch(color).base,
        tintStrength: strength,
        warmth: streak.look.warmth,
      );
    }
  }

  SkyComponent? _sky;

  /// §4.5 danger state for [state]: fewer than 2 tray pieces fit anywhere
  /// (or, with a single piece left, that one doesn't: D047). Never during
  /// game over, which has its own sequence.
  static bool isDanger(GameState state) {
    if (state.isOver) return false;
    final pieces = state.tray.pieces;
    final fits = pieces
        .where((p) => GameEngine.fitsAnywhere(state.board, p.shape))
        .length;
    return fits < math.min(2, pieces.length);
  }

  void _updateDanger() {
    final now = isDanger(_state);
    if (now && !danger.value) _dangerTime = Duration.zero;
    danger.value = now;
  }

  /// The danger pulse (0–1) for the empty wells: a raised cosine on the
  /// `Motion.dangerPulse` cycle from the moment danger began; 0 when safe.
  double get dangerLevel {
    if (!danger.value) return 0;
    final u =
        _dangerTime.inMicroseconds / Motion.dangerPulse.inMicroseconds % 1;
    return 0.5 - 0.5 * math.cos(2 * math.pi * u);
  }

  @override
  void update(double dt) {
    // Flame also calls update(0) from the GameWidget's build: advancing
    // nothing must not notify the HUD then (S20 fix).
    if (!SceneClock.isFrozen && dt > 0) advance(dt);
    super.update(dt);
  }

  @override
  void onRemove() {
    _results.close();
    _states.close();
    danger.dispose();
    ticker.dispose();
    gameOver.dispose();
    super.onRemove();
  }
}

/// Components that recompute their geometry when the screen layout changes.
mixin GameLayoutListener {
  void onLayout();
}
