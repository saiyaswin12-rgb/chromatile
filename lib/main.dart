import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';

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
  runApp(ChromatileApp.fromEnvironment(prefs: prefs));
}
