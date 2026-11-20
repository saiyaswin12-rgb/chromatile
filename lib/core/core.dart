/// Chromatile core: pure-Dart game rules (BUILD_PLAN §8.4).
///
/// Nothing under `lib/core/` may import Flutter, Flame, `dart:ui` or
/// `dart:io`; `test/arch/pure_core_test.dart` enforces this.
library;

export 'bot/bot_player.dart';
export 'config/game_config.dart';
export 'engine/game_engine.dart';
export 'engine/game_event.dart';
export 'engine/game_state.dart';
export 'engine/prism_meter.dart';
export 'engine/prism_piece.dart';
export 'engine/resolution_result.dart';
export 'engine/run_stats.dart';
export 'engine/score_calculator.dart';
export 'engine/streak_tracker.dart';
export 'gen/piece_generator.dart';
export 'gen/rng.dart';
export 'model/board_state.dart';
export 'model/cell.dart';
export 'model/chroma_color.dart';
export 'model/gem.dart';
export 'model/piece.dart';
export 'model/piece_shape.dart';
export 'model/tray.dart';

/// Version of the core rules package. Bumped when rule semantics change.
const String coreRulesVersion = '0.1.0';
