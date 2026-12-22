# lib/services

Save, store (IStoreService), ads (IAdService), analytics, audio, haptics, remote config, MonetizationConfig.

`audio/`: `AudioService` (mix, voices, danger crossfade, ducking) over an `AudioBackend`: `audio_backend_player.dart` (Android/iOS), `audio_backend_web.dart` (Web Audio) or the silent one for tests.
