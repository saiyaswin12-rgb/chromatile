// Architecture guard (BUILD_PLAN §3.9, S12 step 5): no default Material or
// Cupertino look may reach the screen, so nothing under `lib/` may import
// those libraries. The app is a plain `WidgetsApp` with custom glass UI.
import 'dart:io';

import 'package:test/test.dart';

const List<String> forbidden = [
  'package:flutter/material.dart',
  'package:flutter/cupertino.dart',
];

void main() {
  test('nothing in lib/ imports Material or Cupertino', () {
    final directive = RegExp(
      r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    );
    final violations = <String>[];
    final files = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    for (final file in files) {
      for (final m in directive.allMatches(file.readAsStringSync())) {
        if (forbidden.contains(m.group(1))) {
          violations.add('${file.path}: ${m.group(1)}');
        }
      }
    }
    expect(files, isNotEmpty);
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('the guard recognises a Material import', () {
    const source = "import 'package:flutter/material.dart';\n";
    final m = RegExp(
      r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''',
      multiLine: true,
    ).firstMatch(source);
    expect(forbidden, contains(m!.group(1)));
  });
}
