import 'dart:async';

import 'package:flame/game.dart';

import '../core/engine/game_engine.dart';
import '../core/engine/game_state.dart';
import '../core/engine/resolution_result.dart';
import '../core/model/board_state.dart';
import '../core/model/tray.dart';
import '../debug/scene_harness.dart';
import '../services/haptics_service.dart';
import '../theme/skins/candy_glass.dart';
import '../theme/skins/skin_atlas.dart';
import 'board/board_component.dart';
import 'drag_controller.dart';
import 'drag_layer.dart';
import 'game_layout.dart';
import 'tray/tray_component.dart';
import 'vfx/event_player.dart';
import 'vfx/event_timeline.dart';
import 'vfx/particles.dart';
import 'vfx/vfx_layer.dart';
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
  }) : engine = engine ?? GameEngine(),
       haptics = haptics ?? HapticsService(),
       particles = ParticleSystem(seed: seed),
       _seed = seed {
    _state = initial ?? this.engine.newGame(seed: seed, best: best);
    drag
      ..onPickup = (() => this.haptics.play(HapticKind.selection))
      ..isDropLocked = (() => player.isLocked);
  }

  final GameEngine engine;

  /// Drag and drop of tray pieces (S15).
  late final DragController drag = DragController(this);

  /// §4.8 haptics; the screen sets `enabled` from Settings.
  final HapticsService haptics;

  /// The one pooled particle system (§4.9).
  final ParticleSystem particles;

  /// Plays each move's VFX timeline (S16).
  late final EventPlayer player = EventPlayer(
    particles: particles,
    layout: () => _layout,
    haptics: haptics,
  );

  int _seed;
  late GameState _state;
  GameScreenLayout? _layout;
  double _dpr = 1;

  /// Colorblind glyphs on the board blocks (Settings, set by the screen).
  bool glyphs = false;

  final _results = StreamController<ResolutionResult>.broadcast(sync: true);
  final _states = StreamController<GameState>.broadcast(sync: true);
  final Completer<void> _ready = Completer<void>();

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
    await add(SkyComponent());
    await add(BoardComponent());
    await add(TrayComponent());
    await add(VfxLayer());
    await add(DragLayer());
    _prebake();
    ParticleSystem.dot();
    // The first tray pops in (a frozen scene shows it at rest).
    if (!SceneClock.isFrozen) {
      player.play(EventTimeline.deal(_state.tray.pieces.length));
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
      for (final c in children.whereType<GameLayoutListener>()) {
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
  }

  /// Plays [slot] at ([row], [col]) (the piece's top-left); returns the
  /// engine's result. Rejected moves leave [state] unchanged.
  ResolutionResult place(TraySlot slot, int row, int col) {
    final (next, result) = engine.place(_state, slot, row, col);
    _results.add(result);
    if (result.accepted) {
      _state = next;
      player.play(EventTimeline.build(result));
      _states.add(next);
    }
    return result;
  }

  /// Starts a new Classic run, keeping the best score.
  void restart({int? seed}) {
    drag.cancel(instant: true);
    _seed = seed ?? _seed + 1;
    _state = engine.newGame(seed: _seed, best: _state.best);
    engine.clearUndo();
    player
      ..clear()
      ..play(EventTimeline.deal(_state.tray.pieces.length));
    _states.add(_state);
  }

  /// The board to draw: the board before the last move while its piece is
  /// still landing, otherwise the state's.
  BoardState get displayBoard => drag.boardOverride ?? _state.board;

  /// Advances the drag and the effects by [dt] seconds (scene scripts call
  /// it directly; frozen scenes don't advance by themselves).
  void advance(double dt) {
    drag.update(dt);
    player.update(dt);
  }

  @override
  void update(double dt) {
    if (!SceneClock.isFrozen) advance(dt);
    super.update(dt);
  }

  @override
  void onRemove() {
    _results.close();
    _states.close();
    super.onRemove();
  }
}

/// Components that recompute their geometry when the screen layout changes.
mixin GameLayoutListener {
  void onLayout();
}
