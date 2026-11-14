import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../theme/tokens.dart';

/// Every icon of BUILD_PLAN §6.1, custom-painted (no icon fonts, §3.9).
enum ChromaIconKind {
  pause,
  gear,
  shop,
  trophy,
  calendar,
  map,
  coin,
  rotate,
  hammer,
  shuffle,
  undo,
  sound,
  soundOff,
  haptic,
  close,
  back,
  crown,
}

/// A glass-style icon: round-capped strokes on a 24-unit grid with a
/// lamp-lit gradient (bright top-left) and a faint glass fill inside closed
/// shapes. [color] tints it (default `textHigh`); the coin is always gold.
class ChromaIcon extends StatelessWidget {
  const ChromaIcon(this.kind, {this.size = 24, this.color, super.key});

  final ChromaIconKind kind;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: kind.name,
    child: CustomPaint(
      size: Size.square(size),
      painter: ChromaIconPainter(kind, color ?? Tokens.textHigh),
    ),
  );
}

/// Paints a [ChromaIconKind] into its box.
class ChromaIconPainter extends CustomPainter {
  const ChromaIconPainter(this.kind, this.color);

  final ChromaIconKind kind;
  final Color color;

  /// Stroke width in grid units (shared by every icon).
  static const double stroke = 2.1;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final isCoin = kind == ChromaIconKind.coin;
    final top = isCoin ? Tokens.amber.light : color;
    final bottom = isCoin
        ? Tokens.goldDeep
        : Color.lerp(color, Tokens.textMid, 0.55)!;
    final shading = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [top, bottom],
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = shading.createShader(const Rect.fromLTWH(0, 0, 24, 24));
    final glass = Paint()
      ..color = (isCoin ? Tokens.gold : color).withValues(
        alpha: isCoin ? 0.85 : 0.14,
      );
    final solid = Paint()
      ..shader = shading.createShader(const Rect.fromLTWH(0, 0, 24, 24));

    void both(Path p) {
      canvas.drawPath(p, glass);
      canvas.drawPath(p, line);
    }

    switch (kind) {
      case ChromaIconKind.pause:
        canvas.drawRRect(_rr(6, 4.5, 4, 15, 1.6), solid);
        canvas.drawRRect(_rr(14, 4.5, 4, 15, 1.6), solid);
      case ChromaIconKind.gear:
        final teeth = Path();
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          final p1 = Offset(12 + math.cos(a) * 7.2, 12 + math.sin(a) * 7.2);
          final p2 = Offset(12 + math.cos(a) * 9.6, 12 + math.sin(a) * 9.6);
          teeth
            ..moveTo(p1.dx, p1.dy)
            ..lineTo(p2.dx, p2.dy);
        }
        canvas.drawPath(teeth, line..strokeWidth = 3.2);
        line.strokeWidth = stroke;
        both(
          Path()..addOval(
            Rect.fromCircle(center: const Offset(12, 12), radius: 6.6),
          ),
        );
        canvas.drawCircle(const Offset(12, 12), 2.4, line);
      case ChromaIconKind.shop:
        both(
          Path()
            ..moveTo(5, 8.5)
            ..lineTo(19, 8.5)
            ..lineTo(18, 20.5)
            ..lineTo(6, 20.5)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(9, 10.5)
            ..lineTo(9, 7)
            ..arcToPoint(const Offset(15, 7), radius: const Radius.circular(3))
            ..lineTo(15, 10.5),
          line,
        );
      case ChromaIconKind.trophy:
        both(
          Path()
            ..moveTo(7, 4)
            ..lineTo(17, 4)
            ..lineTo(17, 9)
            ..arcToPoint(const Offset(7, 9), radius: const Radius.circular(5))
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(7, 6)
            ..arcToPoint(
              const Offset(7, 11.5),
              radius: const Radius.circular(2.6),
              clockwise: false,
            )
            ..moveTo(17, 6)
            ..arcToPoint(
              const Offset(17, 11.5),
              radius: const Radius.circular(2.6),
            )
            ..moveTo(12, 14)
            ..lineTo(12, 18)
            ..moveTo(8, 20)
            ..lineTo(16, 20),
          line,
        );
      case ChromaIconKind.calendar:
        both(Path()..addRRect(_rr(4, 6, 16, 14, 2.6)));
        canvas.drawPath(
          Path()
            ..moveTo(4, 10.5)
            ..lineTo(20, 10.5)
            ..moveTo(8.5, 3.8)
            ..lineTo(8.5, 7.5)
            ..moveTo(15.5, 3.8)
            ..lineTo(15.5, 7.5),
          line,
        );
        canvas.drawCircle(const Offset(15.5, 15.5), 1.6, solid);
      case ChromaIconKind.map:
        both(
          Path()
            ..moveTo(3.5, 6.5)
            ..lineTo(9, 4.5)
            ..lineTo(15, 6.5)
            ..lineTo(20.5, 4.5)
            ..lineTo(20.5, 17.5)
            ..lineTo(15, 19.5)
            ..lineTo(9, 17.5)
            ..lineTo(3.5, 19.5)
            ..close(),
        );
        canvas.drawPath(
          Path()
            ..moveTo(9, 4.5)
            ..lineTo(9, 17.5)
            ..moveTo(15, 6.5)
            ..lineTo(15, 19.5),
          line,
        );
      case ChromaIconKind.coin:
        canvas.drawCircle(const Offset(12, 12), 8.6, glass);
        canvas.drawCircle(const Offset(12, 12), 8.6, line);
        canvas.drawCircle(
          const Offset(12, 12),
          5.4,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = Tokens.goldDeep.withValues(alpha: 0.8),
        );
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 12), radius: 6.8),
          math.pi * 1.05,
          math.pi * 0.5,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..strokeCap = StrokeCap.round
            ..color = Tokens.textHigh.withValues(alpha: 0.8),
        );
      case ChromaIconKind.rotate:
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(12, 12.5), radius: 7.5),
          -math.pi * 0.9,
          math.pi * 1.55,
          false,
          line,
        );
        canvas.drawPath(
          _arrowHead(const Offset(18.6, 8.8), -0.6 * math.pi),
          solid,
        );
      case ChromaIconKind.hammer:
        // A diagonal handle and a tilted head: the classic hammer shape.
        canvas.drawLine(const Offset(5, 20), const Offset(14, 11), line);
        canvas.save();
        canvas.translate(15.5, 8.5);
        canvas.rotate(math.pi / 4);
        both(Path()..addRRect(_rr(-7, -3.2, 12, 6.4, 1.6)));
        canvas.restore();
      case ChromaIconKind.shuffle:
        canvas.drawPath(
          Path()
            ..moveTo(3.5, 7)
            ..cubicTo(10, 7, 12, 17, 18.5, 17)
            ..moveTo(3.5, 17)
            ..cubicTo(10, 17, 12, 7, 18.5, 7),
          line,
        );
        canvas.drawPath(_arrowHead(const Offset(20.5, 7), 0), solid);
        canvas.drawPath(_arrowHead(const Offset(20.5, 17), 0), solid);
      case ChromaIconKind.undo:
        canvas.drawPath(
          Path()
            ..moveTo(6, 9)
            ..lineTo(14, 9)
            ..arcToPoint(
              const Offset(14, 19.5),
              radius: const Radius.circular(5.25),
            )
            ..lineTo(8.5, 19.5),
          line,
        );
        canvas.drawPath(_arrowHead(const Offset(4.5, 9), math.pi), solid);
      case ChromaIconKind.sound || ChromaIconKind.soundOff:
        both(
          Path()
            ..moveTo(4, 9.5)
            ..lineTo(8, 9.5)
            ..lineTo(13, 5)
            ..lineTo(13, 19)
            ..lineTo(8, 14.5)
            ..lineTo(4, 14.5)
            ..close(),
        );
        if (kind == ChromaIconKind.sound) {
          canvas.drawArc(_circle(13, 12, 4), -0.9, 1.8, false, line);
          canvas.drawArc(_circle(13, 12, 7.5), -0.85, 1.7, false, line);
        } else {
          canvas.drawPath(
            Path()
              ..moveTo(16, 9)
              ..lineTo(21, 15)
              ..moveTo(21, 9)
              ..lineTo(16, 15),
            line,
          );
        }
      case ChromaIconKind.haptic:
        both(Path()..addRRect(_rr(8, 3.5, 8, 17, 2.2)));
        canvas.drawPath(
          Path()
            ..moveTo(4.5, 8)
            ..lineTo(3, 10)
            ..lineTo(4.5, 12)
            ..lineTo(3, 14)
            ..lineTo(4.5, 16)
            ..moveTo(19.5, 8)
            ..lineTo(21, 10)
            ..lineTo(19.5, 12)
            ..lineTo(21, 14)
            ..lineTo(19.5, 16),
          line..strokeWidth = 1.6,
        );
      case ChromaIconKind.close:
        canvas.drawPath(
          Path()
            ..moveTo(6, 6)
            ..lineTo(18, 18)
            ..moveTo(18, 6)
            ..lineTo(6, 18),
          line..strokeWidth = 2.6,
        );
      case ChromaIconKind.back:
        canvas.drawPath(
          Path()
            ..moveTo(15, 4.5)
            ..lineTo(7.5, 12)
            ..lineTo(15, 19.5),
          line..strokeWidth = 2.6,
        );
      case ChromaIconKind.crown:
        // The best-score crown (§6.2).
        both(
          Path()
            ..moveTo(4, 17.5)
            ..lineTo(3, 8)
            ..lineTo(8.5, 12)
            ..lineTo(12, 5)
            ..lineTo(15.5, 12)
            ..lineTo(21, 8)
            ..lineTo(20, 17.5)
            ..close(),
        );
        canvas.drawLine(const Offset(5, 20.5), const Offset(19, 20.5), line);
    }
    canvas.restore();
  }

  static RRect _rr(double l, double t, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));

  static Rect _circle(double x, double y, double r) =>
      Rect.fromCircle(center: Offset(x, y), radius: r);

  /// A small filled arrowhead pointing along [angle] with its tip at [tip].
  static Path _arrowHead(Offset tip, double angle) {
    Offset at(double a, double r) => tip + Offset(math.cos(a), math.sin(a)) * r;
    return Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        at(angle + math.pi * 0.82, 4.6).dx,
        at(angle + math.pi * 0.82, 4.6).dy,
      )
      ..lineTo(
        at(angle - math.pi * 0.82, 4.6).dx,
        at(angle - math.pi * 0.82, 4.6).dy,
      )
      ..close();
  }

  @override
  bool shouldRepaint(ChromaIconPainter old) =>
      old.kind != kind || old.color != color;
}
