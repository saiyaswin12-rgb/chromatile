import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../game/game_layout.dart';
import '../../theme/tokens.dart';
import '../hud/game_hud.dart';
import '../hud/power_up_row.dart';
import '../state/game_session.dart';
import '../state/settings.dart';

/// The Classic game screen (BUILD_PLAN §6.2): the Flame game (sky, board,
/// workbench tray) fills the screen; the HUD and the power-up row are
/// Flutter overlays placed by [GameScreenLayout]. Safe-area aware: the HUD
/// sits below the status bar and the tray pieces above the navigation bar.
class GameScreen extends ConsumerWidget {
  const GameScreen({this.showPowerUps = false, super.key});

  /// Power-ups stay hidden until S40.
  final bool showPowerUps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(chromatileGameProvider);
    final state = ref.watch(gameSessionProvider);
    final best = ref.watch(bestScoreProvider);
    final settings = ref.watch(settingsProvider);
    final media = MediaQuery.of(context);
    final layout = GameScreenLayout.compute(
      media.size,
      insets: media.padding,
      leftHanded: settings.leftHanded,
    );
    game
      ..applyLayout(layout, media.devicePixelRatio)
      ..glyphs = settings.glyphs;
    return ColoredBox(
      color: Tokens.bgDeep,
      child: Stack(
        children: [
          Positioned.fill(child: GameWidget(game: game)),
          Positioned.fromRect(
            rect: layout.hud,
            child: GameHud(
              score: state.score,
              best: best > state.best ? best : state.best,
              leftHanded: layout.leftHanded,
            ),
          ),
          Positioned.fromRect(
            rect: layout.powerUps,
            child: PowerUpRow(visible: showPowerUps),
          ),
        ],
      ),
    );
  }
}
