/// Chromatile core: pure-Dart game rules (BUILD_PLAN §8.4).
///
/// Nothing under `lib/core/` may import Flutter, Flame, `dart:ui` or
/// `dart:io`; `test/arch/pure_core_test.dart` enforces this.
library;

/// Version of the core rules package. Bumped when rule semantics change.
const String coreRulesVersion = '0.1.0';
