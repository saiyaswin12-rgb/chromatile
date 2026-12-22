import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/engine/game_engine.dart';
import '../game/sound_map.dart';
import '../game/vfx/event_timeline.dart';
import '../services/audio/audio_service.dart';
import '../theme/tokens.dart';
import '../theme/typography.dart';
import '../ui/kit/chroma_icon.dart';
import '../ui/kit/glass_button.dart';
import '../ui/kit/glass_panel.dart';
import '../ui/kit/glass_slider.dart';
import '../ui/kit/glass_toggle.dart';
import '../ui/kit/sky_background.dart';
import '../ui/state/game_session.dart';
import 'scenes/game_scenes.dart';

/// The debug Sound Board (S27, GATE-S27): a button for every sound, the
/// combo melody, a depth-3 chain with its real timing, both music loops and
/// the danger low-pass. Opened from the HUD's pause button in debug builds
/// (from Settings once it exists, S30) and with `?scene=sound_board`.
class SoundBoard extends ConsumerStatefulWidget {
  const SoundBoard({this.onClose, super.key});

  /// Null (as a scene): no close button.
  final VoidCallback? onClose;

  /// The depth-3 chain of the `gem_burst` scene: its sounds, each at the
  /// moment it is heard after the drop.
  static List<(Duration, SoundCue)> chainCues() {
    final before = gemBurstState();
    final (slot, row, col) = gemBurstMove;
    final (_, result) = GameEngine().place(before, slot, row, col);
    final timeline = EventTimeline.build(result, before: before.board);
    return [
      for (final cue in SoundMap.forMove(result, timeline))
        (SoundMap.realTime(timeline, cue.start), cue),
    ];
  }

  @override
  ConsumerState<SoundBoard> createState() => _SoundBoardState();
}

class _SoundBoardState extends ConsumerState<SoundBoard> {
  late final AudioService _audio = ref.read(audioServiceProvider);
  late final MusicTrack? _trackBefore = _audio.track;
  late final bool _dangerBefore = _audio.danger;
  final List<Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    // Reads the values to restore before anything changes them.
    (_trackBefore, _dangerBefore);
  }

  @override
  void dispose() {
    _stop();
    _audio
      ..playMusic(_trackBefore)
      ..setDanger(_dangerBefore);
    super.dispose();
  }

  void _stop() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  void _sequence(List<(Duration, SoundCue)> cues) {
    _stop();
    for (final (at, c) in cues) {
      _timers.add(
        Timer(at, () => _audio.play(c.sfx, variant: c.variant, gain: c.gain)),
      );
    }
  }

  List<(Duration, SoundCue)> _every(
    int ms,
    int count,
    SoundCue Function(int) f,
  ) => [for (var i = 0; i < count; i++) (Duration(milliseconds: ms * i), f(i))];

  void _music(MusicTrack track, bool on) => setState(
    () => on
        ? _audio.playMusic(track)
        : _audio.track == track
        ? _audio.playMusic(null)
        : null,
  );

  static String _name(Sfx s) => switch (s) {
    Sfx.prismArrive => 'prism arrive',
    Sfx.newBest => 'new best',
    Sfx.gameOver => 'game over',
    Sfx.uiTap => 'UI tap',
    Sfx.uiBack => 'UI back',
    Sfx.clear1 => 'clear 1',
    Sfx.clear2 => 'clear 2',
    Sfx.clear3 => 'clear 3',
    Sfx.clear4 => 'clear 4',
    _ => s.name,
  };

  @override
  Widget build(BuildContext context) {
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: Typography.caption.copyWith(letterSpacing: 0.8),
      ),
    );
    Widget toggle(String text, bool value, ValueChanged<bool>? onChanged) =>
        SizedBox(
          height: 44,
          child: Row(
            children: [
              Expanded(child: Text(text, style: Typography.bodyStrong)),
              GlassToggle(value: value, onChanged: onChanged, label: text),
            ],
          ),
        );
    Widget slider(
      String text,
      double value,
      ValueChanged<double> onChanged,
    ) => Row(
      spacing: 12,
      children: [
        SizedBox(width: 62, child: Text(text, style: Typography.bodyStrong)),
        Expanded(
          child: GlassSlider(value: value, onChanged: onChanged, label: text),
        ),
      ],
    );
    // One size for every sound: three per row.
    Widget grid(List<Widget> buttons) => Column(
      spacing: 8,
      children: [
        for (var i = 0; i < buttons.length; i += 3)
          Row(
            spacing: 8,
            children: [
              for (var k = i; k < i + 3; k++)
                Expanded(
                  child: k < buttons.length ? buttons[k] : const SizedBox(),
                ),
            ],
          ),
      ],
    );
    Widget button(String label, VoidCallback onTap) =>
        _PadButton(label: label, onTap: onTap);
    final track = _audio.track;
    return SkyBackground(
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: [
                SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Sound Board',
                          style: Typography.displayBold.copyWith(fontSize: 24),
                        ),
                      ),
                      if (widget.onClose != null)
                        Semantics(
                          button: true,
                          label: 'Close',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _audio.play(Sfx.uiBack);
                              widget.onClose!();
                            },
                            child: const SizedBox.square(
                              dimension: 44,
                              child: Center(
                                child: ChromaIcon(
                                  ChromaIconKind.close,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (_audio.deviceSilent)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'Your phone is on silent or vibrate, so the game is '
                      'muted. Turn the ringer on to listen.',
                      style: Typography.bodyRegular.copyWith(
                        color: Tokens.gold,
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                GlassPanel(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Column(
                    children: [
                      toggle(
                        'Menu music',
                        track == MusicTrack.menu,
                        (on) => _music(MusicTrack.menu, on),
                      ),
                      toggle(
                        'Game music',
                        track == MusicTrack.game,
                        (on) => _music(MusicTrack.game, on),
                      ),
                      toggle(
                        'Danger filter',
                        _audio.danger,
                        track == MusicTrack.game
                            ? (on) => setState(() => _audio.setDanger(on))
                            : null,
                      ),
                      slider(
                        'Sounds',
                        _audio.sfxVolume,
                        (v) => setState(() => _audio.sfxVolume = v),
                      ),
                      slider(
                        'Music',
                        _audio.musicVolume,
                        (v) => setState(() => _audio.musicVolume = v),
                      ),
                    ],
                  ),
                ),
                heading('In play'),
                grid([
                  button(
                    'Combo',
                    () => _sequence(
                      _every(
                        380,
                        Sfx.chime.files.length,
                        (i) => SoundCue(
                          Duration.zero,
                          Sfx.chime,
                          variant: Sfx.chimeFor(i + 1),
                        ),
                      ),
                    ),
                  ),
                  button('Chain ×3', () => _sequence(SoundBoard.chainCues())),
                  button(
                    'Place ×20',
                    () => _sequence(
                      _every(
                        450,
                        20,
                        (_) => const SoundCue(Duration.zero, Sfx.place),
                      ),
                    ),
                  ),
                ]),
                heading('Every sound'),
                grid([
                  for (final s in Sfx.values)
                    button(_name(s), () => _audio.play(s)),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A glass button whose label shrinks to fit a third of the row.
class _PadButton extends StatelessWidget {
  const _PadButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => FittedBox(
      fit: BoxFit.scaleDown,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: box.maxWidth),
        child: IntrinsicWidth(
          child: GlassButton(
            label: label,
            height: 44,
            expand: true,
            onTap: onTap,
          ),
        ),
      ),
    ),
  );
}
