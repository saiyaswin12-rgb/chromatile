import 'package:flutter/widgets.dart';

import '../../services/audio_service.dart';

/// Hands the app's [AudioService] to the UI kit, so buttons, toggles and
/// sliders play their §5 UI sounds (`uiTap`, `uiBack`) and give the web its
/// first user gesture for audio. Without a scope (widget tests, scenes)
/// the kit stays silent.
class AudioScope extends InheritedWidget {
  const AudioScope({required this.audio, required super.child, super.key});

  final AudioService audio;

  static AudioService? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AudioScope>()?.audio;

  /// Plays [sfx] through the nearest scope's service, if there is one.
  static void play(BuildContext context, Sfx sfx) {
    final audio = maybeOf(context);
    if (audio == null) return;
    audio
      ..userGesture()
      ..playSfx(sfx);
  }

  @override
  bool updateShouldNotify(AudioScope oldWidget) => audio != oldWidget.audio;
}
