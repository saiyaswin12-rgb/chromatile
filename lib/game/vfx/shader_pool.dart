import 'dart:ui' as ui;

/// Instances of one fragment program, one per drawn object (a gem's id, a
/// tray slot, …). Each object drawn with its own uniforms gets its own
/// [ui.FragmentShader], so no draw can see another object's uniform values
/// (D039). At most [capacity] instances are kept; the least recently used
/// key is dropped beyond that.
final class ShaderPool {
  ShaderPool(this.program, {this.capacity = 32});

  final ui.FragmentProgram program;
  final int capacity;

  // Insertion order = recency (a hit moves the key to the end).
  final Map<Object, ui.FragmentShader> _byKey = {};

  /// The shader for [key], created on first use.
  ui.FragmentShader forKey(Object key) {
    final hit = _byKey.remove(key);
    if (hit != null) return _byKey[key] = hit;
    if (_byKey.length >= capacity) _byKey.remove(_byKey.keys.first);
    return _byKey[key] = program.fragmentShader();
  }

  /// How many instances exist (tests, diagnostics).
  int get size => _byKey.length;
}
