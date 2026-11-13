// Architecture guard (BUILD_PLAN P0.5, §0.4 rule 5): `lib/core/**` is pure
// Dart. It must not import Flutter, Flame, `dart:ui` or `dart:io`, directly or
// through a relative path that escapes `lib/core/`.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// URI prefixes that are forbidden inside `lib/core/`.
const List<String> forbiddenPrefixes = [
  'package:flutter',
  'package:flame',
  'dart:ui',
  'dart:io',
];

final RegExp _directive = RegExp(
  r'''^\s*(?:import|export|part)\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// Returns a description of every forbidden directive in [source], which lives
/// at [filePath] inside [coreDir].
List<String> violationsIn(String source, String filePath, String coreDir) {
  final violations = <String>[];
  for (final match in _directive.allMatches(source)) {
    final uri = match.group(1)!;
    if (forbiddenPrefixes.any(uri.startsWith)) {
      violations.add('$filePath: forbidden import "$uri"');
    } else if (uri.startsWith('package:chromatile/') &&
        !uri.startsWith('package:chromatile/core/')) {
      violations.add('$filePath: imports outside core "$uri"');
    } else if (!uri.contains(':')) {
      final target = p.normalize(p.join(p.dirname(filePath), uri));
      if (!p.isWithin(coreDir, target)) {
        violations.add('$filePath: relative import escapes core "$uri"');
      }
    }
  }
  return violations;
}

void main() {
  final coreDir = p.normalize(p.absolute('lib', 'core'));

  test('lib/core contains Dart files to check', () {
    final files = Directory(coreDir)
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));
    expect(files, isNotEmpty);
  });

  test('lib/core/** imports no Flutter, Flame, dart:ui or dart:io', () {
    final violations = <String>[];
    for (final file in Directory(coreDir).listSync(recursive: true)) {
      if (file is File && file.path.endsWith('.dart')) {
        final path = p.normalize(file.absolute.path);
        violations.addAll(violationsIn(file.readAsStringSync(), path, coreDir));
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  group('the scanner itself', () {
    final file = p.join(coreDir, 'engine', 'x.dart');

    test('flags every forbidden prefix', () {
      for (final prefix in forbiddenPrefixes) {
        final uri = prefix.startsWith('dart:') ? prefix : '$prefix/x.dart';
        expect(violationsIn("import '$uri';", file, coreDir), hasLength(1));
      }
      expect(
        violationsIn(
          'import "package:flame_audio/flame_audio.dart";',
          file,
          coreDir,
        ),
        hasLength(1),
      );
      expect(violationsIn("export 'dart:ui';", file, coreDir), hasLength(1));
    });

    test('flags imports that leave lib/core', () {
      expect(
        violationsIn("import '../../game/x.dart';", file, coreDir),
        hasLength(1),
      );
      expect(
        violationsIn("import 'package:chromatile/ui/x.dart';", file, coreDir),
        hasLength(1),
      );
    });

    test('allows pure Dart and in-core imports', () {
      const ok = '''
import 'dart:math';
import 'dart:collection';
import 'package:crypto/crypto.dart';
import 'package:chromatile/core/model/cell.dart';
import '../model/cell.dart';
''';
      expect(violationsIn(ok, file, coreDir), isEmpty);
    });
  });
}
