import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/audio_service.dart';
import '../kit/audio_scope.dart';
import 'settings.dart';

/// The app's [AudioService]. Silent unless `main` overrides it with the
/// platform one (scenes and tests stay silent).
final audioServiceProvider = Provider<AudioService>(
  (ref) => AudioService.silent(),
);

/// Keeps the [AudioService] in step with the app (S27): the player's sound
/// settings (§6.4), the app lifecycle (everything stops in the
/// background) and the [AudioScope] the UI kit plays its sounds through.
class AudioHost extends ConsumerStatefulWidget {
  const AudioHost({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AudioHost> createState() => _AudioHostState();
}

class _AudioHostState extends ConsumerState<AudioHost> {
  late final AppLifecycleListener _lifecycle;

  AudioService get _audio => ref.read(audioServiceProvider);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => _audio.pauseApp(),
      onPause: () => _audio.pauseApp(),
      onShow: () => _audio.resumeApp(),
      onResume: () => _audio.resumeApp(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final audio = ref.watch(audioServiceProvider);
    final s = ref.watch(settingsProvider);
    audio.applySettings(
      sound: s.sound,
      music: s.music,
      sfxVolume: s.sfxVolume,
      musicVolume: s.musicVolume,
    );
    return AudioScope(audio: audio, child: widget.child);
  }
}
