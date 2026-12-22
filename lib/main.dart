import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'debug/scene_harness.dart';
import 'services/audio_service.dart';
import 'services/audioplayers_backend.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The best score lives in shared_preferences until SaveData (S31). If
  // the store can't open, the game still runs with the best in memory.
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } on Object catch (e) {
    debugPrint('SharedPreferences unavailable: $e');
  }
  // §5 audio (S27): preloads in the background; sounds asked for before
  // their file is ready are skipped.
  // Scenes stay silent (captures, benches), except the Sound Board.
  final scene = SceneRequest.resolve();
  final audible =
      scene == null || SceneHarness.audibleScenes.contains(scene.id);
  final audio = audible ? AudioService(AudioplayersBackend()) : null;
  if (audio != null) unawaited(audio.init());
  runApp(ChromatileApp(scene: scene, prefs: prefs, audio: audio));
}
