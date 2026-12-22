import 'package:flutter/widgets.dart';

import '../core/model/chroma_color.dart';
import '../game/vfx/caustic_overlay.dart';
import '../game/vfx/gem_renderer.dart';
import '../game/vfx/prism_piece_renderer.dart';
import '../game/vfx/rim_fire.dart';
import '../game/vfx/ripple.dart';
import '../game/vfx/sky/sky_renderer.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/kit/sky_background.dart';
import 'sound_board.dart';
import 'scene_ready.dart';
import 'scenes/board_scenes.dart';
import 'scenes/chain_bench.dart';
import 'scenes/game_scenes.dart';
import 'scenes/look_scenes.dart';
import 'scenes/play_bench.dart';
import 'scenes/skin_scenes.dart';
import 'scenes/sky_bench.dart';
import 'scenes/tokens_swatch.dart';
import 'scenes/ui_kit_gallery.dart';
import 'scenes/vfx_scenes.dart';

/// Which scene to show and at what frozen time (BUILD_PLAN §9.1).
@immutable
final class SceneRequest {
  const SceneRequest(this.id, this.t);

  /// Reads `?scene=<id>&t=<ms>` from the page URL on web, or
  /// `--dart-define=SCENE=<id>` / `--dart-define=T=<ms>` (the §9.2 Android
  /// check). The URL wins when both are present. Null when no scene is
  /// requested (the normal app runs).
  static SceneRequest? resolve({Uri? url}) {
    final query = (url ?? Uri.base).queryParameters;
    const defineScene = String.fromEnvironment('SCENE');
    const defineT = int.fromEnvironment('T');
    final id = query['scene'] ?? (defineScene.isEmpty ? null : defineScene);
    if (id == null || id.isEmpty) return null;
    final t = int.tryParse(query['t'] ?? '') ?? defineT;
    return SceneRequest(id, Duration(milliseconds: t < 0 ? 0 : t));
  }

  final String id;

  /// The frozen scene time.
  final Duration t;

  @override
  bool operator ==(Object other) =>
      other is SceneRequest && other.id == id && other.t == t;

  @override
  int get hashCode => Object.hash(id, t);

  @override
  String toString() => 'SceneRequest($id, t=${t.inMilliseconds} ms)';
}

/// The global clock every animated system reads (shaders, particles,
/// ambient motion). In a scene it is frozen at the requested `t`, so a
/// capture is the same every time.
abstract final class SceneClock {
  static Duration? _frozen;

  /// True while a scene has frozen time.
  static bool get isFrozen => _frozen != null;

  /// The frozen time, or null when time runs normally.
  static Duration? get frozen => _frozen;

  /// Freezes the clock at [t] (null unfreezes it).
  static void freeze(Duration? t) => _frozen = t;

  /// [running] (time since the system started) unless the clock is
  /// frozen, in which case the frozen time.
  static Duration now(Duration running) => _frozen ?? running;
}

/// What a scene builder gets: the frozen time and the fixed seed.
@immutable
final class SceneContext {
  const SceneContext({required this.t, required this.seed});

  final Duration t;

  /// Seed for anything random in the scene (Rng, particles, variants).
  final int seed;
}

typedef SceneBuilder = Widget Function(BuildContext context, SceneContext s);

/// Deterministic scenes for the §9 visual protocol, opened with
/// `?scene=<id>&t=<ms>` (web) or `--dart-define=SCENE=…` (Android).
abstract final class SceneHarness {
  /// Every scene uses this seed, so captures are reproducible.
  static const int seed = 20261114;

  /// The registered scenes, in capture order. Phases add theirs here.
  static final Map<String, SceneBuilder> scenes = {
    'tokens_swatch': (context, s) => const TokensSwatchScene(),
    'sky_default': (context, s) => const SkyBackground(),
    'sky_tint_orchid': (context, s) => SkyBackground(
      params: SkyParams(
        tint: Tokens.swatch(ChromaColor.orchid).base,
        tintStrength: 1,
      ),
    ),
    'sky_reduced': (context, s) =>
        const SkyBackground(params: SkyParams(reducedMotion: true)),
    'sky_bench': (context, s) => const SkyBenchScene(),
    'skin_candyGlass': (context, s) => const SkinCandyGlassScene(),
    'blocks_on_sky': (context, s) => const BlocksOnSkyScene(),
    'gem_formed': (context, s) => const GemFormedScene(),
    'prism_piece_tray': (context, s) => const PrismPieceTrayScene(),
    'caustic_closeup': (context, s) => const CausticCloseupScene(),
    'vfx_bench': (context, s) => const VfxBenchScene(),
    'board_empty': (context, s) => const BoardEmptyScene(),
    'board_midgame': (context, s) => const BoardMidgameScene(),
    'drag_preview_static': (context, s) => const DragPreviewStaticScene(),
    'ui_kit_gallery': (context, s) => const UiKitGalleryScene(),
    'look_midgame': (context, s) => const LookMidgameScene(),
    'game_screen_layout': (context, s) => const GameScreenLayoutScene(),
    'game_screen_left_handed': (context, s) =>
        const GameScreenLayoutScene(leftHanded: true),
    'drag_preview': (context, s) =>
        GameScreenLayoutScene(script: (game) => dragScript(game, s.t)),
    'line_clear': (context, s) => GameScreenLayoutScene(
      initial: lineClearState,
      script: (game) => lineClearScript(game, s.t),
    ),
    'danger_state': (context, s) => GameScreenLayoutScene(
      initial: dangerState,
      script: (game) => dangerScript(game, s.t),
    ),
    'game_over_results': (context, s) => GameScreenLayoutScene(
      initial: gameOverState,
      script: (game) => gameOverScript(game, s.t),
    ),
    'drop_squash': (context, s) => GameScreenLayoutScene(
      initial: dropState,
      script: (game) => dropScript(game, s.t),
    ),
    'gem_fusion': (context, s) => GameScreenLayoutScene(
      initial: gemFusionState,
      script: (game) => gemFusionScript(game, s.t),
    ),
    'prism_clear': (context, s) => GameScreenLayoutScene(
      initial: prismClearState,
      script: (game) => prismClearScript(game, s.t),
    ),
    'gem_burst': (context, s) => GameScreenLayoutScene(
      initial: gemBurstState,
      script: (game) => gemBurstScript(game, s.t),
    ),
    'meter_full': (context, s) =>
        const GameScreenLayoutScene(initial: meterFullState),
    'meter_charge': (context, s) => GameScreenLayoutScene(
      initial: meterChargeState,
      script: (game) => meterChargeScript(game, s.t),
    ),
    'prism_piece_arrival': (context, s) => GameScreenLayoutScene(
      initial: meterChargeState,
      script: (game) => prismArrivalScript(game, s.t),
    ),
    'prism_recolor': (context, s) => GameScreenLayoutScene(
      initial: prismRecolorState,
      script: (game) => prismRecolorScript(game, s.t),
    ),
    'pristine': (context, s) => GameScreenLayoutScene(
      initial: pristineState,
      script: (game) => pristineScript(game, s.t),
    ),
    for (var n = 1; n <= 6; n++) ...{
      'combo_streak$n': (context, s) => GameScreenLayoutScene(
        initial: () => comboState(n),
        script: (game) => comboScript(game, s.t),
      ),
      'combo_punch$n': (context, s) => GameScreenLayoutScene(
        initial: () => comboState(n),
        script: (game) => comboScript(game, s.t, settled: false),
      ),
    },
    'streak_break': (context, s) => GameScreenLayoutScene(
      initial: streakBreakState,
      script: (game) => streakBreakScript(game, s.t),
    ),
    'sound_board': (context, s) => const SoundBoard(),
    'play_bench': (context, s) => const PlayBenchScene(),
    'chain_bench': (context, s) => const ChainBenchScene(),
    'storm_bench': (context, s) =>
        ChainBenchScene.storm(variant: s.t.inMilliseconds),
  };

  /// Scenes that run live instead of freezing time (benchmarks).
  static const Set<String> liveScenes = {
    'sky_bench',
    'vfx_bench',
    'play_bench',
    'chain_bench',
    'storm_bench',
  };

  /// Async assets every scene needs before it can render its final frame
  /// (shaders, atlases). The host waits for all of them.
  static final List<Future<Object?> Function()> preloads = [
    SkyRenderer.load,
    CausticOverlay.load,
    GemRenderer.load,
    PrismPieceRenderer.load,
    RippleEffect.load,
    RimFire.load,
  ];

  static final List<Future<void>> _holds = [];

  /// Makes the host wait for [until] (e.g. a Flame game's own loading)
  /// before it signals the capture tool. Scenes call it while building.
  static void holdReadyUntil(Future<void> until) => _holds.add(until);

  /// Waits for every held future, then forgets them.
  static Future<void> _awaitHolds() async {
    while (_holds.isNotEmpty) {
      final pending = List.of(_holds);
      _holds.clear();
      await Future.wait(pending);
    }
  }
}

/// Shows the scene [request] asks for, frozen at its time, and signals the
/// capture tool once it has painted.
class SceneHost extends StatefulWidget {
  const SceneHost({required this.request, super.key});

  final SceneRequest request;

  @override
  State<SceneHost> createState() => _SceneHostState();
}

class _SceneHostState extends State<SceneHost> {
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    final live = SceneHarness.liveScenes.contains(widget.request.id);
    SceneClock.freeze(live ? null : widget.request.t);
    Future.wait([for (final load in SceneHarness.preloads) load()]).then((_) {
      if (!mounted) return;
      setState(() => _loaded = true);
      _markReadyAfterTwoFrames();
    }, onError: (Object e) => markSceneReady('error:preload failed: $e'));
  }

  // Two frames: the first lays out and loads glyphs, the second paints with
  // them; then, once anything the scene held for (SceneHarness.holdReadyUntil)
  // is done, two more frames, and the capture tool may take its screenshot.
  void _markReadyAfterTwoFrames({bool held = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!held && SceneHarness._holds.isNotEmpty) {
          SceneHarness._awaitHolds().then(
            (_) {
              if (mounted) _markReadyAfterTwoFrames(held: true);
            },
            onError: (Object e) =>
                markSceneReady('error:scene load failed: $e'),
          );
          WidgetsBinding.instance.scheduleFrame();
          return;
        }
        final known = SceneHarness.scenes.containsKey(widget.request.id);
        markSceneReady(
          known
              ? 'ok:${widget.request.id}'
              : 'error:unknown scene ${widget.request.id}',
        );
      });
      WidgetsBinding.instance.scheduleFrame();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const ColoredBox(color: Tokens.bgDeep);
    final builder = SceneHarness.scenes[widget.request.id];
    if (builder == null) return _UnknownScene(widget.request.id);
    return builder(
      context,
      SceneContext(t: widget.request.t, seed: SceneHarness.seed),
    );
  }
}

class _UnknownScene extends StatelessWidget {
  const _UnknownScene(this.id);

  final String id;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Tokens.bgDeep,
    child: Center(
      child: Text(
        'Unknown scene "$id".\nScenes: ${SceneHarness.scenes.keys.join(', ')}',
        textAlign: TextAlign.center,
        style: Typography.bodyRegular,
      ),
    ),
  );
}
