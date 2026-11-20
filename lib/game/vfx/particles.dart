import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../core/gen/rng.dart';
import '../../core/model/chroma_color.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';

/// Particle kinds (BUILD_PLAN §4.2): glass shards (triangles that spin and
/// fall, with an additive glow) and soft glow sparks (additive).
enum ParticleKind { shard, spark }

/// One pooled particle system for the whole game (§4.9: ≤ 400 live
/// particles). Fixed-size typed arrays, no allocation per particle; when
/// full, a new particle replaces the oldest one. Shards draw as one
/// `drawVertices` call plus one additive glow pass; sparks as one additive
/// `drawAtlas` call of a pre-rendered soft dot.
final class ParticleSystem {
  ParticleSystem({this.capacity = maxParticles, int seed = 1})
    : _rng = Rng(seed),
      _x = Float32List(capacity),
      _y = Float32List(capacity),
      _vx = Float32List(capacity),
      _vy = Float32List(capacity),
      _rot = Float32List(capacity),
      _spin = Float32List(capacity),
      _size = Float32List(capacity),
      _age = Float32List(capacity),
      _life = Float32List(capacity),
      _gravity = Float32List(capacity),
      _color = Int32List(capacity),
      _kind = Uint8List(capacity),
      _born = Int32List(capacity);

  /// The §4.9 budget.
  static const int maxParticles = 400;

  final int capacity;
  final Rng _rng;
  final Float32List _x, _y, _vx, _vy, _rot, _spin, _size, _age, _life;
  final Float32List _gravity;
  final Int32List _color;
  final Uint8List _kind;
  final Int32List _born;

  int _count = 0;
  int _serial = 0;
  int _peak = 0;

  /// Live particles now.
  int get count => _count;

  /// The most live particles at once since [resetPeak].
  int get peak => _peak;

  void resetPeak() => _peak = _count;

  void clear() => _count = 0;

  double _rand(double a, double b) => a + (b - a) * _rng.nextDouble();

  /// Adds one particle; when the pool is full the oldest is replaced.
  void spawn(
    ParticleKind kind, {
    required Offset at,
    required Offset velocity,
    required double size,
    required double life,
    required Color color,
    double gravity = 0,
    double spin = 0,
    double rotation = 0,
  }) {
    int i;
    if (_count < capacity) {
      i = _count++;
    } else {
      i = 0;
      for (var k = 1; k < _count; k++) {
        if (_born[k] < _born[i]) i = k;
      }
    }
    _x[i] = at.dx;
    _y[i] = at.dy;
    _vx[i] = velocity.dx;
    _vy[i] = velocity.dy;
    _size[i] = size;
    _life[i] = life;
    _age[i] = 0;
    _gravity[i] = gravity;
    _spin[i] = spin;
    _rot[i] = rotation;
    _color[i] = color.toARGB32();
    _kind[i] = kind.index;
    _born[i] = _serial++;
    if (_count > _peak) _peak = _count;
  }

  /// §4.2: 6–10 glass shards (gravity 1400 px/s², random spin, 600–900 ms)
  /// and 4 soft sparks for a cell of side [cell] centered at [center].
  /// Speeds, sizes and the spark life are not spec values (D046).
  ///
  /// With a [palette] (a Prism Clear, §4.3) the cell shatters into
  /// rainbow shards: shards and sparks take the palette's colors in turn,
  /// starting at a random one.
  void burstCell(
    Offset center,
    double cell,
    Color shard,
    Color glow, {
    List<Color>? palette,
  }) {
    final n =
        Motion.shardsMin +
        _rng.nextInt(Motion.shardsMax - Motion.shardsMin + 1);
    final lifeMin = Motion.shardLifeMin.inMicroseconds / 1e6;
    final lifeMax = Motion.shardLifeMax.inMicroseconds / 1e6;
    final first = palette == null ? 0 : _rng.nextInt(palette.length);
    Color pick(int k, Color fallback) =>
        palette == null ? fallback : palette[(first + k) % palette.length];
    for (var k = 0; k < n; k++) {
      final a = _rand(0, 2 * math.pi);
      final speed = _rand(2.5, 9) * cell;
      spawn(
        ParticleKind.shard,
        at: center + Offset(_rand(-0.3, 0.3) * cell, _rand(-0.3, 0.3) * cell),
        velocity: Offset(math.cos(a) * speed, math.sin(a) * speed - 4 * cell),
        size: _rand(0.12, 0.24) * cell,
        life: _rand(lifeMin, lifeMax),
        color: pick(k, shard),
        gravity: Motion.shardGravity,
        spin: _rand(-14, 14),
        rotation: _rand(0, 2 * math.pi),
      );
    }
    for (var k = 0; k < Motion.clearSparks; k++) {
      final a = _rand(0, 2 * math.pi);
      final speed = _rand(1, 3.5) * cell;
      spawn(
        ParticleKind.spark,
        at: center,
        velocity: Offset(math.cos(a) * speed, math.sin(a) * speed - cell),
        size: _rand(0.35, 0.6) * cell,
        life: _rand(0.35, 0.55),
        // Rainbow sparks are dimmer: many hues add up to white.
        color: palette == null
            ? glow
            : pick(k + 2, glow).withValues(alpha: 0.45),
        gravity: 0.2 * Motion.shardGravity,
      );
    }
  }

  /// A Gem Fusion's crystal pop (§4.3): [count] soft `glow` sparks thrown
  /// out from the gem's center (not spec values, D050).
  void fusionSparks(Offset center, double cell, Color glow, {int count = 10}) {
    for (var k = 0; k < count; k++) {
      final a = 2 * math.pi * (k + _rand(0, 0.6)) / count;
      final speed = _rand(2.5, 4.5) * cell;
      spawn(
        ParticleKind.spark,
        at: center + Offset(math.cos(a), math.sin(a)) * (0.7 * cell),
        velocity: Offset(math.cos(a) * speed, math.sin(a) * speed),
        size: _rand(0.3, 0.5) * cell,
        life: _rand(0.3, 0.45),
        color: glow,
      );
    }
  }

  /// The NEW BEST confetti glass burst (§4.5): [shards] glass shards in all
  /// five chroma colors and gold, thrown up and out from [at], plus gold
  /// sparks. Counts, speeds and lives are not spec values (D047).
  void confetti(Offset at, double cell, {int shards = 42}) {
    final colors = [
      for (final c in ChromaColor.values) Tokens.swatch(c).base,
      Tokens.gold,
    ];
    for (var k = 0; k < shards; k++) {
      final a = _rand(-math.pi * 0.95, -math.pi * 0.05);
      final speed = _rand(4, 12) * cell;
      spawn(
        ParticleKind.shard,
        at: at + Offset(_rand(-1.2, 1.2) * cell, _rand(-0.2, 0.2) * cell),
        velocity: Offset(math.cos(a) * speed, math.sin(a) * speed),
        size: _rand(0.16, 0.3) * cell,
        life: _rand(0.9, 1.4),
        color: colors[k % colors.length],
        gravity: 0.8 * Motion.shardGravity,
        spin: _rand(-12, 12),
        rotation: _rand(0, 2 * math.pi),
      );
    }
    for (var k = 0; k < 10; k++) {
      final a = _rand(-math.pi, 0);
      final speed = _rand(1.5, 5) * cell;
      spawn(
        ParticleKind.spark,
        at: at,
        velocity: Offset(math.cos(a) * speed, math.sin(a) * speed),
        size: _rand(0.5, 0.9) * cell,
        life: _rand(0.5, 0.8),
        color: Tokens.gold,
        gravity: 0.2 * Motion.shardGravity,
      );
    }
  }

  /// Moves every particle by [dt] seconds and removes the dead.
  void update(double dt) {
    var i = 0;
    while (i < _count) {
      _age[i] += dt;
      if (_age[i] >= _life[i]) {
        _removeAt(i);
        continue;
      }
      _vy[i] += _gravity[i] * dt;
      _x[i] += _vx[i] * dt;
      _y[i] += _vy[i] * dt;
      _rot[i] += _spin[i] * dt;
      i++;
    }
  }

  void _removeAt(int i) {
    final last = --_count;
    if (i == last) return;
    _x[i] = _x[last];
    _y[i] = _y[last];
    _vx[i] = _vx[last];
    _vy[i] = _vy[last];
    _rot[i] = _rot[last];
    _spin[i] = _spin[last];
    _size[i] = _size[last];
    _age[i] = _age[last];
    _life[i] = _life[last];
    _gravity[i] = _gravity[last];
    _color[i] = _color[last];
    _kind[i] = _kind[last];
    _born[i] = _born[last];
  }

  // Alpha: full, then fading over the last 40% of life.
  double _alpha(int i) {
    final t = _age[i] / _life[i];
    return t < 0.6 ? 1 : (1 - (t - 0.6) / 0.4).clamp(0.0, 1.0);
  }

  static ui.Image? _dot;
  static const int _dotPx = 64;

  /// Bakes the soft glow dot once (call during loading).
  static ui.Image dot() {
    final cached = _dot;
    if (cached != null) return cached;
    final rec = ui.PictureRecorder();
    const r = _dotPx / 2;
    Canvas(rec).drawCircle(
      const Offset(r, r),
      r,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(r, r), r, [
          const Color(0xFFFFFFFF),
          const Color(0x00FFFFFF),
        ]),
    );
    return _dot = rec.endRecording().toImageSync(_dotPx, _dotPx);
  }

  /// Draws every live particle.
  void paint(Canvas canvas) {
    if (_count == 0) return;
    final positions = <Offset>[];
    final colors = <Color>[];
    final glowXf = <RSTransform>[];
    final glowColors = <Color>[];
    final glowRects = <Rect>[];
    const src = Rect.fromLTWH(0, 0, _dotPx * 1.0, _dotPx * 1.0);
    for (var i = 0; i < _count; i++) {
      final a = _alpha(i);
      final base = Color(_color[i]);
      final s = _size[i];
      if (_kind[i] == ParticleKind.shard.index) {
        final c = base.withValues(alpha: base.a * a);
        for (var k = 0; k < 3; k++) {
          // A slightly irregular triangle (one long point).
          final ang = _rot[i] + k * 2 * math.pi / 3;
          final len = k == 0 ? s * 1.4 : s * 0.8;
          positions.add(
            Offset(_x[i] + math.cos(ang) * len, _y[i] + math.sin(ang) * len),
          );
          colors.add(c);
        }
        // Its additive glow.
        glowXf.add(_dotXf(i, s * 3.2));
        glowColors.add(base.withValues(alpha: base.a * 0.35 * a));
        glowRects.add(src);
      } else {
        glowXf.add(_dotXf(i, s * 2));
        glowColors.add(base.withValues(alpha: base.a * 0.85 * a));
        glowRects.add(src);
      }
    }
    if (positions.isNotEmpty) {
      canvas.drawVertices(
        ui.Vertices(ui.VertexMode.triangles, positions, colors: colors),
        BlendMode.dst,
        Paint(),
      );
    }
    canvas.drawAtlas(
      dot(),
      glowXf,
      glowRects,
      glowColors,
      BlendMode.modulate,
      null,
      Paint()..blendMode = BlendMode.plus,
    );
  }

  RSTransform _dotXf(int i, double diameter) => RSTransform.fromComponents(
    rotation: 0,
    scale: diameter / _dotPx,
    anchorX: _dotPx / 2,
    anchorY: _dotPx / 2,
    translateX: _x[i],
    translateY: _y[i],
  );
}
