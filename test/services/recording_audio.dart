import 'package:chromatile/services/audio/audio_service.dart';

/// Records what the [AudioService] asks the platform for.
class RecordingAudioBackend extends SilentAudioBackend {
  final Map<String, int> loaded = {};
  final List<String> prepared = [];
  final List<(String, double)> played = [];

  /// Running loops and their volume.
  final Map<String, double> loops = {};
  final Map<String, String?> aligned = {};
  final Map<String, int> starts = {};
  bool paused = false;
  bool silent = false;
  void Function(bool)? _onSilent;

  void changeSilent(bool value) {
    silent = value;
    _onSilent?.call(value);
  }

  @override
  Future<void> loadSfx(Map<String, int> voices) async => loaded.addAll(voices);
  @override
  void playSfx(String asset, double volume) => played.add((asset, volume));
  @override
  Future<void> prepareLoop(String asset) async => prepared.add(asset);
  @override
  Future<void> startLoop(String asset, double volume, {String? alignTo}) async {
    loops[asset] = volume;
    aligned[asset] = alignTo;
    starts[asset] = (starts[asset] ?? 0) + 1;
  }

  @override
  void setLoopVolume(String asset, double volume) => loops[asset] = volume;
  @override
  void stopLoop(String asset) => loops.remove(asset);
  @override
  void pauseLoops() => paused = true;
  @override
  void resumeLoops() => paused = false;
  @override
  Future<bool> isDeviceSilent() async => silent;
  @override
  void listenDeviceSilent(void Function(bool silent) onChange) =>
      _onSilent = onChange;
}
