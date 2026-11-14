import 'package:flutter/widgets.dart';

import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../kit/chroma_icon.dart';

/// The row of 4 small glass power-up circles above the tray (BUILD_PLAN
/// §6.2, §2.10), each with a count badge. Visual only until S40, and
/// hidden until then ([visible] false keeps its space, so the board never
/// moves when the row appears).
class PowerUpRow extends StatelessWidget {
  const PowerUpRow({
    this.counts = const [0, 0, 0, 0],
    this.visible = false,
    super.key,
  });

  /// Counts for rotate, hammer, shuffle and undo.
  final List<int> counts;
  final bool visible;

  static const List<ChromaIconKind> kinds = [
    ChromaIconKind.rotate,
    ChromaIconKind.hammer,
    ChromaIconKind.shuffle,
    ChromaIconKind.undo,
  ];

  /// A circle's diameter, dp.
  static const double diameter = 40;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.expand();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 18,
      children: [
        for (final (i, kind) in kinds.indexed)
          _PowerUpCircle(kind: kind, count: counts[i]),
      ],
    );
  }
}

class _PowerUpCircle extends StatelessWidget {
  const _PowerUpCircle({required this.kind, required this.count});

  final ChromaIconKind kind;
  final int count;

  @override
  Widget build(BuildContext context) {
    const d = PowerUpRow.diameter;
    return SizedBox(
      width: d + 8,
      height: d + 8,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: d,
            height: d,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Tokens.bgGlow.withValues(alpha: 0.62),
                  Tokens.bgMid.withValues(alpha: 0.40),
                ],
              ),
              border: Border.all(color: Tokens.boardRim),
            ),
            child: Center(child: ChromaIcon(kind, size: 22)),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: const BoxDecoration(
                color: Tokens.goldDeep,
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
              child: Text(
                '$count',
                style: Typography.caption.copyWith(
                  fontSize: 10,
                  color: Tokens.textHigh,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
