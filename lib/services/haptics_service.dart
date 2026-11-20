import 'package:flutter/services.dart';

/// The haptic kinds of BUILD_PLAN §4.8: pickup and UI taps `selection`,
/// place `light`, clear `medium`, Prism Clear and Gem Burst `heavy`.
enum HapticKind { selection, light, medium, heavy }

/// Plays §4.8 haptics; does nothing while [enabled] is false (Settings →
/// haptics). Subclasses (tests) override [perform].
class HapticsService {
  HapticsService({this.enabled = true});

  bool enabled;

  void play(HapticKind kind) {
    if (enabled) perform(kind);
  }

  /// Fires the platform haptic (a no-op where the platform has none).
  void perform(HapticKind kind) {
    final Future<void> done = switch (kind) {
      HapticKind.selection => HapticFeedback.selectionClick(),
      HapticKind.light => HapticFeedback.lightImpact(),
      HapticKind.medium => HapticFeedback.mediumImpact(),
      HapticKind.heavy => HapticFeedback.heavyImpact(),
    };
    done.ignore();
  }
}

/// Records instead of vibrating (tests, scenes).
class RecordingHaptics extends HapticsService {
  RecordingHaptics({super.enabled});

  final List<HapticKind> played = [];

  @override
  void perform(HapticKind kind) => played.add(kind);
}
