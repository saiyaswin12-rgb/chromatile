import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/typography.dart';
import 'scene_ready.dart';
import 'scenes/tokens_swatch.dart';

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
  };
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
  @override
  void initState() {
    super.initState();
    SceneClock.freeze(widget.request.t);
    // Two frames: the first lays out and loads glyphs, the second paints
    // with them; then the capture tool may take its screenshot.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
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
