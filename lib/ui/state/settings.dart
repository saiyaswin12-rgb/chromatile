import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The player's settings (BUILD_PLAN §6.4). In memory for now; they move
/// into `SaveData` in S31 and get their screen in S30.
@immutable
final class Settings {
  const Settings({
    this.sound = true,
    this.music = true,
    this.soundVolume = 1,
    this.musicVolume = 1,
    this.haptics = true,
    this.glyphs = false,
    this.reduceMotion = false,
    this.leftHanded = false,
  });

  static const Settings defaults = Settings();

  final bool sound;
  final bool music;

  /// The §5 volume sliders (0–1), kept while [sound] or [music] is off.
  final double soundVolume;
  final double musicVolume;
  final bool haptics;

  /// Colorblind glyphs on the blocks.
  final bool glyphs;
  final bool reduceMotion;

  /// Mirrors the game HUD (§6.2).
  final bool leftHanded;

  Settings copyWith({
    bool? sound,
    bool? music,
    double? soundVolume,
    double? musicVolume,
    bool? haptics,
    bool? glyphs,
    bool? reduceMotion,
    bool? leftHanded,
  }) => Settings(
    sound: sound ?? this.sound,
    music: music ?? this.music,
    soundVolume: soundVolume ?? this.soundVolume,
    musicVolume: musicVolume ?? this.musicVolume,
    haptics: haptics ?? this.haptics,
    glyphs: glyphs ?? this.glyphs,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    leftHanded: leftHanded ?? this.leftHanded,
  );

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.sound == sound &&
      other.music == music &&
      other.soundVolume == soundVolume &&
      other.musicVolume == musicVolume &&
      other.haptics == haptics &&
      other.glyphs == glyphs &&
      other.reduceMotion == reduceMotion &&
      other.leftHanded == leftHanded;

  @override
  int get hashCode => Object.hash(
    sound,
    music,
    soundVolume,
    musicVolume,
    haptics,
    glyphs,
    reduceMotion,
    leftHanded,
  );
}

/// Holds [Settings]; `update` replaces them.
class SettingsNotifier extends Notifier<Settings> {
  @override
  Settings build() => Settings.defaults;

  void update(Settings Function(Settings) change) => state = change(state);
}

final settingsProvider = NotifierProvider<SettingsNotifier, Settings>(
  SettingsNotifier.new,
);
