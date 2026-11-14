import 'package:flutter/widgets.dart';

/// App-wide scrolling without any platform overscroll effect (the Android
/// glow/stretch reads as default Material, §3.9): lists bounce softly
/// instead, everywhere.
class ChromatileScrollBehavior extends ScrollBehavior {
  const ChromatileScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}
