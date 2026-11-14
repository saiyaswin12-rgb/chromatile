import 'dart:io';

import 'package:flutter/services.dart';

/// Loads the bundled fonts (BUILD_PLAN §3.8) into the test engine, so
/// layout tests measure the real glyphs instead of the test font (whose
/// glyphs are all 1 em wide). Safe to call more than once.
Future<void> loadRealFonts() async {
  if (_loaded) return;
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  await (FontLoader(
    'Unbounded',
  )..addFont(read('assets/fonts/Unbounded-Variable.ttf'))).load();
  await (FontLoader('Outfit')
        ..addFont(read('assets/fonts/Outfit-Regular.ttf'))
        ..addFont(read('assets/fonts/Outfit-SemiBold.ttf')))
      .load();
  _loaded = true;
}

bool _loaded = false;
