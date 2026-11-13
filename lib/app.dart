import 'package:flutter/widgets.dart';

/// Root widget.
///
/// P0.8 smoke-test screen: a full-screen `bgDeep` background with the title.
/// This is the only placeholder allowed by BUILD_PLAN §0.4 rule 6; the colour
/// moves to `Tokens.bgDeep` in S07 and the screen is replaced in S12/S28.
class ChromatileApp extends StatelessWidget {
  const ChromatileApp({super.key});

  /// `bgDeep` from BUILD_PLAN §3.2 (temporary literal until `tokens.dart`).
  static const Color _bgDeep = Color(0xFF0A0718);

  @override
  Widget build(BuildContext context) {
    return WidgetsApp(
      title: 'Chromatile',
      color: _bgDeep,
      debugShowCheckedModeBanner: false,
      builder: (context, _) => const ColoredBox(
        color: _bgDeep,
        child: Center(
          child: Text(
            'Chromatile',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 32,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}
