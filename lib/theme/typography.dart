import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// Text styles (BUILD_PLAN §3.8). Display and score use **Unbounded**
/// (600, 800), UI body uses **Outfit** (400, 600), both bundled.
///
/// Unbounded is bundled as a variable font, so its weight is selected on the
/// `wght` axis with [FontVariation] as well as [FontWeight] (D033).
abstract final class Typography {
  static const String display = 'Unbounded';
  static const String body = 'Outfit';

  static const TextStyle _unbounded600 = TextStyle(
    fontFamily: display,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation('wght', 600)],
    color: Tokens.textHigh,
    height: 1.1,
  );

  static const TextStyle _unbounded800 = TextStyle(
    fontFamily: display,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation('wght', 800)],
    color: Tokens.textHigh,
    height: 1.1,
  );

  /// Big titles and the logo text: Unbounded 800.
  static const TextStyle displayBold = TextStyle(
    fontFamily: display,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation('wght', 800)],
    fontSize: 32,
    color: Tokens.textHigh,
    height: 1.1,
  );

  /// Section titles and buttons: Unbounded 600.
  static TextStyle get displaySemi => _unbounded600.copyWith(fontSize: 20);

  /// The in-game score: Unbounded 800 at §6.2's 44 sp.
  static TextStyle get score =>
      _unbounded800.copyWith(fontSize: Tokens.scoreSize);

  /// The best score under it: Outfit 600, 14 sp, `textMid` (§6.2).
  static const TextStyle best = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: Tokens.bestSize,
    color: Tokens.textMid,
    height: 1.2,
  );

  /// Combo badge and big callouts: Unbounded 800.
  static TextStyle get callout => _unbounded800.copyWith(fontSize: 28);

  /// UI body text: Outfit 400.
  static const TextStyle bodyRegular = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w400,
    fontSize: 16,
    color: Tokens.textHigh,
    height: 1.35,
  );

  /// Emphasised UI text and labels: Outfit 600.
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w600,
    fontSize: 16,
    color: Tokens.textHigh,
    height: 1.35,
  );

  /// Secondary text: Outfit 400 in `textMid`.
  static const TextStyle caption = TextStyle(
    fontFamily: body,
    fontWeight: FontWeight.w400,
    fontSize: 13,
    color: Tokens.textMid,
    height: 1.3,
  );
}

/// Text whose digits each sit centered in a cell as wide as the widest
/// digit of [style] (BUILD_PLAN §3.8), so a counting number never jitters.
/// Other characters (separators, signs) keep their natural width.
class FixedDigitText extends StatelessWidget {
  const FixedDigitText(
    this.text, {
    required this.style,
    this.digitScaleY,
    super.key,
  });

  final String text;
  final TextStyle style;

  /// The vertical scale of the digit `fromRight` places from the right (0 =
  /// the last digit), e.g. a counting score's tick (§4.5). Null: 1.
  final double Function(int fromRight)? digitScaleY;

  /// The widest digit's advance for [style] in [direction].
  static double digitWidth(
    TextStyle style, {
    TextScaler scaler = TextScaler.noScaling,
    TextDirection direction = TextDirection.ltr,
  }) {
    var widest = 0.0;
    for (var d = 0; d <= 9; d++) {
      final painter = TextPainter(
        text: TextSpan(text: '$d', style: style),
        textDirection: direction,
        textScaler: scaler,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }
    return widest;
  }

  static bool _isDigit(int unit) => unit >= 0x30 && unit <= 0x39;

  @override
  Widget build(BuildContext context) {
    final scaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
    final width = digitWidth(
      style,
      scaler: scaler,
      direction: Directionality.maybeOf(context) ?? TextDirection.ltr,
    );
    final units = text.codeUnits;
    var digitsLeft = units.where(_isDigit).length;
    Widget digit(int unit) {
      final fromRight = --digitsLeft;
      final child = Text(
        String.fromCharCode(unit),
        style: style,
        textAlign: TextAlign.center,
        maxLines: 1,
        softWrap: false,
      );
      final sy = digitScaleY?.call(fromRight) ?? 1;
      return SizedBox(
        width: width,
        child: sy == 1
            ? child
            : Transform(
                alignment: Alignment.bottomCenter,
                transform: Matrix4.diagonal3Values(1, sy, 1),
                child: child,
              ),
      );
    }

    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final unit in units)
            if (_isDigit(unit))
              digit(unit)
            else
              Text(
                String.fromCharCode(unit),
                style: style,
                maxLines: 1,
                softWrap: false,
              ),
        ],
      ),
    );
  }
}
