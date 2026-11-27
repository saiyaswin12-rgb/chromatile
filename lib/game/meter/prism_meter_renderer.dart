import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:flutter/painting.dart';

import '../../core/model/chroma_color.dart';
import '../../theme/tokens.dart';
import '../game_layout.dart';

/// What the Prism Meter shows at one moment (§4.3, §6.2): how full each
/// of its 3 facets is ([fills], 0–1, left to right), each facet's ping
/// progress ([pings], 0–1; negative: none), and how strongly the whole
/// meter glows as charged ([charged], 0–1: full, a Prism Piece pending).
@immutable
final class MeterView {
  const MeterView({
    required this.fills,
    this.pings = const [-1, -1, -1],
    this.charged = 0,
  });

  /// A meter at rest with [facets] lit; [charged] when a Prism Piece is
  /// pending.
  factory MeterView.steady(int facets, {bool charged = false}) => MeterView(
    fills: [for (var i = 0; i < 3; i++) i < facets ? 1.0 : 0.0],
    charged: charged ? 1 : 0,
  );

  final List<double> fills;
  final List<double> pings;
  final double charged;

  @override
  bool operator ==(Object other) =>
      other is MeterView &&
      listEquals(other.fills, fills) &&
      listEquals(other.pings, pings) &&
      other.charged == charged;

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(fills), Object.hashAll(pings), charged);
}

/// Where the Prism Meter sits (§6.2): 3 crystal facets in an arc centered
/// on the board's top edge, like a crown set on the slab. The middle facet
/// rests on the edge; the outer ones lean out along the arc (a circle
/// [radius] around [arcCenter], at [angles] from vertical). Sizes are
/// fractions of the board cell (not spec values, D052).
@immutable
final class PrismMeterGeometry {
  const PrismMeterGeometry._({
    required this.arcCenter,
    required this.radius,
    required this.centers,
    required this.length,
    required this.width,
  });

  factory PrismMeterGeometry.of(GameScreenLayout l) {
    final cell = l.cell;
    final length = cell * lengthCells;
    final radius = cell * radiusCells;
    final top = Offset(l.board.center.dx, l.board.top - length / 2);
    final arcCenter = top + Offset(0, radius);
    return PrismMeterGeometry._(
      arcCenter: arcCenter,
      radius: radius,
      centers: [for (final a in angles) arcCenter + _dir(a) * radius],
      length: length,
      width: cell * widthCells,
    );
  }

  /// The facets' angles from vertical, radians (left, middle, right).
  static const List<double> angles = [-0.47, 0, 0.47];
  static const double lengthCells = 0.86;
  static const double widthCells = 0.5;
  static const double radiusCells = 2.3;

  final Offset arcCenter;
  final double radius;

  /// The facets' centers (screen coordinates).
  final List<Offset> centers;

  /// A facet's long axis (pointing out of the arc) and width, dp.
  final double length;
  final double width;

  /// The middle of the meter (where the discharge leaves from).
  Offset get center => centers[1];

  /// The unit vector at [angle] from straight up.
  static Offset _dir(double angle) => Offset(math.sin(angle), -math.cos(angle));

  /// A facet's crystal outline in its own frame: centered at the origin,
  /// its outer tip up (−y), [length] long and [width] wide.
  static Path facetPath(double length, double width) {
    final l = length / 2;
    final w = width / 2;
    return Path()
      ..moveTo(0, -l)
      ..lineTo(w, -l * 0.32)
      ..lineTo(w * 0.72, l * 0.6)
      ..lineTo(0, l)
      ..lineTo(-w * 0.72, l * 0.6)
      ..lineTo(-w, -l * 0.32)
      ..close();
  }

  @override
  bool operator ==(Object other) =>
      other is PrismMeterGeometry &&
      other.arcCenter == arcCenter &&
      other.radius == radius &&
      other.length == length;

  @override
  int get hashCode => Object.hash(arcCenter, radius, length);
}

/// Draws the Prism Meter (BUILD_PLAN §4.3, §6.2): a brass mount along the
/// arc, and 3 crystal facets that fill with spectral light from their base
/// up. An empty facet is dark glass with a faint edge; a lit one holds the
/// 5 chroma colors flowing outward under a white core, with a halo; a full
/// meter (a Prism Piece pending) breathes and its arc glows. A facet
/// lighting up pings: a white flash and a ring.
abstract final class PrismMeterRenderer {
  static final Map<(double, double), Path> _paths = {};

  static Path _facet(double length, double width) =>
      _paths[(length, width)] ??= PrismMeterGeometry.facetPath(length, width);

  /// The 5 chroma glows, in spectrum (enum) order.
  static final List<Color> _spectrum = [
    for (final c in ChromaColor.values) Tokens.swatch(c).glow,
  ];

  // Even stops for the spectrum plus its first color again (a seamless
  // repeat).
  static final List<double> _spectrumStops = [
    for (var i = 0; i <= ChromaColor.values.length; i++)
      i / ChromaColor.values.length,
  ];

  /// Paints the meter [view] of [g] at [time].
  static void paint(
    Canvas canvas,
    PrismMeterGeometry g,
    MeterView view, {
    required Duration time,
  }) {
    final t = time.inMicroseconds / 1e6;
    final breath = 0.5 + 0.5 * math.sin(t * 2 * math.pi / 1.6);
    final charged = view.charged;
    _paintMount(canvas, g, charged, breath);
    for (var i = 0; i < 3; i++) {
      _paintFacet(
        canvas,
        g,
        i,
        view.fills[i].clamp(0, 1).toDouble(),
        view.pings[i],
        charged,
        breath,
        t,
      );
    }
  }

  // The brass arc the facets sit in, its shadow, and (charged) its glow.
  static void _paintMount(
    Canvas canvas,
    PrismMeterGeometry g,
    double charged,
    double breath,
  ) {
    const sweep = 0.62;
    final rect = Rect.fromCircle(center: g.arcCenter, radius: g.radius);
    const start = -math.pi / 2 - sweep;
    canvas
      ..drawArc(
        rect.shift(const Offset(0, 1.5)),
        start,
        2 * sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 6
          ..color = Tokens.bgDeep.withValues(alpha: 0.55),
      )
      ..drawArc(
        rect,
        start,
        2 * sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 3
          ..shader = ui.Gradient.linear(
            g.arcCenter + Offset(-g.radius, -g.radius),
            g.arcCenter + Offset(g.radius, -g.radius * 0.6),
            [Tokens.gold, Tokens.goldDeep, Tokens.goldDeep],
            const [0, 0.55, 1],
          ),
      );
    if (charged > 0) {
      canvas
        ..drawArc(
          rect,
          start,
          2 * sweep,
          false,
          Paint()
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = g.width * 0.9
            ..color = Tokens.lampWarm.withValues(
              alpha: charged * (0.10 + 0.08 * breath),
            ),
        )
        ..drawArc(
          rect,
          start,
          2 * sweep,
          false,
          Paint()
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 2
            ..color = Tokens.textHigh.withValues(
              alpha: charged * (0.45 + 0.3 * breath),
            ),
        );
    }
  }

  static void _paintFacet(
    Canvas canvas,
    PrismMeterGeometry g,
    int i,
    double fill,
    double ping,
    double charged,
    double breath,
    double t,
  ) {
    final l = g.length;
    final w = g.width;
    final c = g.centers[i];
    final path = _facet(l, w);

    // The halo behind a lit facet (stronger while the meter is charged).
    final halo = fill * (0.34 + charged * (0.18 + 0.22 * breath));
    if (halo > 0.01) {
      canvas.drawCircle(
        c,
        l * 1.25,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(
            c,
            l * 1.25,
            [
              Tokens.textHigh.withValues(alpha: halo * 0.55),
              Tokens.lampWarm.withValues(alpha: halo * 0.30),
              Tokens.lampWarm.withValues(alpha: 0),
            ],
            const [0, 0.35, 1],
          ),
      );
    }

    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(PrismMeterGeometry.angles[i]);

    // A brass socket under the facet's base.
    canvas
      ..drawCircle(
        Offset(0, l * 0.5),
        w * 0.36,
        Paint()..color = Tokens.bgDeep.withValues(alpha: 0.6),
      )
      ..drawCircle(
        Offset(0, l * 0.46),
        w * 0.28,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(-w * 0.28, l * 0.3),
            Offset(w * 0.28, l * 0.6),
            [Tokens.gold, Tokens.goldDeep],
          ),
      );

    // Dark glass body.
    canvas.drawPath(
      path,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, -l / 2), Offset(0, l / 2), [
          Color.lerp(
            Tokens.bgGlow,
            Tokens.bgDeep,
            0.35,
          )!.withValues(alpha: 0.92),
          Tokens.bgDeep.withValues(alpha: 0.95),
        ]),
    );

    // Spectral light rising from the base to the fill level, its bands
    // flowing outward.
    if (fill > 0) {
      canvas
        ..save()
        ..clipPath(path)
        ..clipRect(Rect.fromLTRB(-w, l / 2 - fill * l, w, l / 2));
      final phase = (t * 0.55) % 1 * l;
      canvas
        ..drawRect(
          Rect.fromLTRB(-w, -l, w, l),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(0, l / 2 - phase),
              Offset(0, -l / 2 - phase),
              [..._spectrum, _spectrum.first],
              _spectrumStops,
              TileMode.repeated,
            ),
        )
        // The white core down the middle.
        ..drawRect(
          Rect.fromLTRB(-w, -l, w, l),
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(-w / 2, 0),
              Offset(w / 2, 0),
              [
                Tokens.textHigh.withValues(alpha: 0),
                Tokens.textHigh.withValues(alpha: 0.62 + 0.2 * charged),
                Tokens.textHigh.withValues(alpha: 0),
              ],
              const [0, 0.5, 1],
            ),
        );
      // The fill's bright meniscus while it is still rising.
      if (fill < 1) {
        final y = l / 2 - fill * l;
        canvas.drawRect(
          Rect.fromLTRB(-w, y, w, y + l * 0.12),
          Paint()..color = Tokens.textHigh.withValues(alpha: 0.7),
        );
      }
      canvas.restore();
    }

    // The crystal's cut: edges and ridge lines.
    final edge = 0.28 + 0.6 * fill;
    canvas
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 1.2
          ..color = Tokens.textHigh.withValues(alpha: edge),
      )
      ..drawPath(
        Path()
          ..moveTo(0, -l / 2)
          ..lineTo(0, l * 0.18)
          ..moveTo(-w / 2, -l * 0.16)
          ..lineTo(0, l * 0.18)
          ..lineTo(w / 2, -l * 0.16)
          ..moveTo(0, l * 0.18)
          ..lineTo(0, l / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = Tokens.textHigh.withValues(alpha: 0.12 + 0.25 * fill),
      )
      // A small specular glint on the upper left face.
      ..drawPath(
        Path()
          ..moveTo(-w * 0.12, -l * 0.36)
          ..lineTo(-w * 0.36, -l * 0.18)
          ..lineTo(-w * 0.3, -l * 0.04)
          ..close(),
        Paint()..color = Tokens.textHigh.withValues(alpha: 0.18 + 0.4 * fill),
      );

    // The ping: a white flash over the facet.
    if (ping >= 0 && ping < 1) {
      final k = math.pow(1 - ping, 2).toDouble();
      canvas.drawPath(
        path,
        Paint()..color = Tokens.textHigh.withValues(alpha: 0.85 * k),
      );
    }
    canvas.restore();

    // ...and a ring spreading from it.
    if (ping >= 0 && ping < 1) {
      final e = 1 - math.pow(1 - ping, 3).toDouble();
      final fade = 1 - ping;
      canvas.drawCircle(
        c,
        l * (0.45 + 0.95 * e),
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 * fade + 0.5
          ..color = Tokens.textHigh.withValues(alpha: 0.8 * fade),
      );
    }
  }
}
