import 'audio_backend_player.dart'
    if (dart.library.js_interop) 'audio_backend_web.dart';

/// What [AudioService] needs from the platform: one-shots with a voice
/// limit and volume-controlled loops. Android and iOS use `flame_audio`
/// players, the web the browser's Web Audio (one context, gapless loops).
abstract interface class AudioBackend {
  /// The platform's backend.
  factory AudioBackend.platform() => createPlatformBackend();

  /// Loads every one-shot of [voices] (asset → copies that may sound at
  /// once), ready to start without a delay.
  Future<void> loadSfx(Map<String, int> voices);

  /// Starts one-shot [asset] at [volume] (0–1); past its voice limit the
  /// oldest copy is cut. A sound that isn't loaded yet is skipped.
  void playSfx(String asset, double volume);

  /// Loads loop [asset] ahead, so it starts without a delay.
  Future<void> prepareLoop(String asset);

  /// Starts looping [asset] at [volume], at the same position as the
  /// running loop [alignTo] if given.
  Future<void> startLoop(String asset, double volume, {String? alignTo});

  void setLoopVolume(String asset, double volume);

  /// Stops [asset]; it starts from the beginning next time.
  void stopLoop(String asset);

  /// Freezes the loops where they are (app in the background) and
  /// continues them.
  void pauseLoops();
  void resumeLoops();

  /// The player touched the screen: browsers allow sound from then on.
  void unlock();

  /// The device is on silent or vibrate.
  Future<bool> isDeviceSilent();

  /// Calls [onChange] when the device's silent mode changes.
  void listenDeviceSilent(void Function(bool silent) onChange);

  Future<void> dispose();
}

/// Plays nothing: tests, scenes, benchmarks.
class SilentAudioBackend implements AudioBackend {
  const SilentAudioBackend();

  @override
  Future<void> loadSfx(Map<String, int> voices) async {}
  @override
  void playSfx(String asset, double volume) {}
  @override
  Future<void> prepareLoop(String asset) async {}
  @override
  void unlock() {}
  @override
  Future<void> startLoop(
    String asset,
    double volume, {
    String? alignTo,
  }) async {}
  @override
  void setLoopVolume(String asset, double volume) {}
  @override
  void stopLoop(String asset) {}
  @override
  void pauseLoops() {}
  @override
  void resumeLoops() {}
  @override
  Future<bool> isDeviceSilent() async => false;
  @override
  void listenDeviceSilent(void Function(bool silent) onChange) {}
  @override
  Future<void> dispose() async {}
}
