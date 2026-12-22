import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../debug/sound_board.dart';
import '../../game/chromatile_game.dart';
import '../../game/game_layout.dart';
import '../../services/audio/audio_service.dart';
import '../../services/haptics_service.dart';
import '../../theme/tokens.dart';
import '../hud/game_hud.dart';
import '../hud/power_up_row.dart';
import '../hud/results_card.dart';
import '../kit/ui_feedback.dart';
import '../state/game_session.dart';
import '../state/settings.dart';

/// The Classic game screen (BUILD_PLAN §6.2): the Flame game (sky, board,
/// workbench tray) fills the screen; the HUD, the power-up row and the
/// results card are Flutter overlays placed by [GameScreenLayout]. Safe-area
/// aware: the HUD sits below the status bar and the tray pieces above the
/// navigation bar.
class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({this.showPowerUps = false, super.key});

  /// Power-ups stay hidden until S40.
  final bool showPowerUps;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  // The app pausing mid-drag (call, home button) puts the piece back.
  late final AppLifecycleListener _lifecycle;

  void _cancelDrag() => ref.read(chromatileGameProvider).drag.cancel();

  late final AudioService _audio = ref.read(audioServiceProvider);

  // Debug builds only: the pause button opens the Sound Board until the
  // pause menu and Settings exist (S30).
  bool _soundBoard = false;

  void _showSoundBoard(bool show) => setState(() => _soundBoard = show);

  void _onAction(UiAction action) {
    ref.read(chromatileGameProvider).haptics.play(HapticKind.selection);
    _audio.play(action == UiAction.back ? Sfx.uiBack : Sfx.uiTap);
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: _cancelDrag,
      onHide: () {
        _cancelDrag();
        _audio.pause();
      },
      onPause: _cancelDrag,
      onShow: _audio.resume,
    );
    _audio.playMusic(MusicTrack.game);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
      ..glyphs = settings.glyphs
      ..haptics.enabled = settings.haptics;
    _audio
      ..sfxVolume = settings.sound ? settings.soundVolume : 0
      ..musicVolume = settings.music ? settings.musicVolume : 0;
    final screen = ColoredBox(
      color: Tokens.bgDeep,
      child: Stack(
        children: [
          Positioned.fill(child: GameWidget(game: game)),
          Positioned.fromRect(
            rect: layout.hud,
            child: GameHud(
              ticker: game.ticker,
              best: best > state.best ? best : state.best,
              runBest: game.runBest,
              leftHanded: layout.leftHanded,
              onPause: kDebugMode ? () => _showSoundBoard(true) : null,
            ),
          ),
          Positioned.fromRect(
            rect: layout.powerUps,
            child: PowerUpRow(visible: widget.showPowerUps),
          ),
          Positioned.fill(
            child: ResultsOverlay(game: game, layout: layout),
          ),
          if (_soundBoard)
            Positioned.fill(
              child: SoundBoard(onClose: () => _showSoundBoard(false)),
            ),
        ],
      ),
    );
    return UiFeedback(
      onAction: _onAction,
      // Browsers only allow sound after a touch.
      child: Listener(
        onPointerDown: (_) => _audio.unlock(),
        onPointerUp: (_) => _audio.unlock(),
        child: screen,
      ),
    );
  }
}

/// The results card rising over the emptied board at the end of the §4.6
/// game-over sequence, on the game clock (so scenes capture it exactly).
class ResultsOverlay extends StatelessWidget {
  const ResultsOverlay({required this.game, required this.layout, super.key});

  final ChromatileGame game;
  final GameScreenLayout layout;

  /// The card's width: the board's, capped (dp).
  static const double maxWidth = 380;

  @override
  Widget build(BuildContext context) {
    final over = game.gameOver;
    return ListenableBuilder(
      listenable: over,
      builder: (context, _) {
        if (!over.resultsShown) return const SizedBox.shrink();
        final rise = over.cardRise;
        final state = game.state;
        final width = layout.board.width.clamp(0.0, maxWidth);
        // The card rests centered between the HUD and the workbench ledge
        // (scaled down on short screens).
        final area = Rect.fromLTRB(
          0,
          layout.hud.bottom,
          layout.screen.width,
          layout.tray.top - 8,
        );
        return Stack(
          children: [
            // A light veil over the greyed game, fading in with the card.
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: Tokens.bgDeep.withValues(
                    alpha: 0.38 * rise.clamp(0.0, 1.0),
                  ),
                ),
              ),
            ),
            Positioned.fromRect(
              rect: area,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Transform.translate(
                  offset: Offset(0, (1 - rise) * layout.screen.height * 0.75),
                  child: SizedBox(
                    width: width,
                    child: ResultsCard(
                      score: state.score,
                      shownScore: over.resultsScore(state.score),
                      runBest: game.runBest,
                      stats: game.stats,
                      onReplay: game.restart,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
