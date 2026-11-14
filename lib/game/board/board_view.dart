import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/model/board_state.dart';
import '../../debug/scene_harness.dart';
import 'board_layout.dart';
import 'board_preview.dart';
import 'board_renderer.dart';

/// The board as a Flutter widget (screens, scenes, the home attract mode);
/// the Flame `BoardComponent` (S14) wraps the same [BoardRenderer].
/// Time comes from `SceneClock`, so scenes freeze it.
class BoardView extends StatefulWidget {
  const BoardView({
    required this.board,
    required this.layout,
    this.preview,
    this.rimIntensity = 0,
    this.glyphs = false,
    super.key,
  });

  final BoardState board;
  final BoardLayout layout;
  final BoardPreview? preview;

  /// 0–1 streak rim light (§4.4).
  final double rimIntensity;

  /// Colorblind glyphs on the blocks.
  final bool glyphs;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(
    (elapsed) => setState(() => _elapsed = elapsed),
  );
  Duration _elapsed = Duration.zero;
  late BoardRenderer _renderer = BoardRenderer(widget.layout);

  @override
  void initState() {
    super.initState();
    if (!SceneClock.isFrozen) _ticker.start();
  }

  @override
  void didUpdateWidget(BoardView old) {
    super.didUpdateWidget(old);
    if (old.layout != widget.layout) {
      _renderer.dispose();
      _renderer = BoardRenderer(widget.layout);
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(widget.layout.size),
    painter: _BoardViewPainter(
      _renderer,
      widget,
      SceneClock.now(_elapsed),
      MediaQuery.devicePixelRatioOf(context),
    ),
  );
}

class _BoardViewPainter extends CustomPainter {
  _BoardViewPainter(this.renderer, this.view, this.time, this.dpr);

  final BoardRenderer renderer;
  final BoardView view;
  final Duration time;
  final double dpr;

  @override
  void paint(Canvas canvas, Size size) => renderer.paint(
    canvas,
    view.board,
    time: time,
    dpr: dpr,
    rimIntensity: view.rimIntensity,
    preview: view.preview,
    glyphs: view.glyphs,
  );

  @override
  bool shouldRepaint(_BoardViewPainter old) =>
      old.time != time ||
      old.view.board != view.board ||
      old.view.preview != view.preview ||
      old.view.rimIntensity != view.rimIntensity ||
      old.dpr != dpr;
}
