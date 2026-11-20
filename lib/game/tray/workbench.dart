import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../core/config/game_config.dart';
import '../../core/gen/rng.dart';
import '../../core/model/piece.dart';
import '../../core/model/piece_shape.dart';
import '../../debug/scene_harness.dart';
import '../../theme/skins/block_skin.dart';
import '../../theme/skins/candy_glass.dart';
import '../../theme/skins/skin_atlas.dart';
import '../../theme/tokens.dart';
import '../vfx/prism_piece_renderer.dart';

/// Draws the workbench ledge the tray rests on (BUILD_PLAN §3.1 signature
/// element 3, §6.2): a `benchWood` plank across the full width with
/// `benchWoodLight` grain, a 3 dp `goldDeep` brass strip along its top edge,
/// and the lamp's warm light falling on its left side. Pieces sit on it at
/// the tray scale and cast their colored light onto the wood (§3.4 layer 0).
///
/// Shared by the [Workbench] widget (scenes) and the Flame `TrayComponent`.
final class WorkbenchRenderer {
  WorkbenchRenderer({this.skin = const CandyGlass()});

  final BlockSkin skin;

  ui.Picture? _grain;
  Size? _grainSize;

  /// The tray slot under x = [dx] on a bench [width] wide.
  static int slotAt(double dx, double width) =>
      (dx / (width / GameConfig.traySize)).floor().clamp(
        0,
        GameConfig.traySize - 1,
      );

  /// The rectangle of slot [slot] on a bench of [size] (below the brass
  /// strip and above [bottomInset], the navigation bar).
  static Rect slotRect(int slot, Size size, {double bottomInset = 0}) {
    final w = size.width / GameConfig.traySize;
    return Rect.fromLTWH(
      w * slot,
      Tokens.brassStrip,
      w,
      size.height - Tokens.brassStrip - bottomInset,
    );
  }

  /// The gap between a tray piece's cells: the board gap at the tray scale,
  /// so a tray piece is the board piece scaled by `Tokens.trayPieceScale`.
  static const double trayGap = Tokens.cellGap * Tokens.trayPieceScale;

  /// The top-left of a [shape] resting in [slot], centered in the slot,
  /// with cells [cell] dp wide.
  static Offset pieceOrigin(
    int slot,
    PieceShape shape,
    Size size,
    double cell, {
    double bottomInset = 0,
  }) {
    final w = shape.width * cell + (shape.width - 1) * trayGap;
    final h = shape.height * cell + (shape.height - 1) * trayGap;
    final area = slotRect(slot, size, bottomInset: bottomInset);
    return Offset(
      area.left + (area.width - w) / 2,
      area.top + (area.height - h) / 2,
    );
  }

  /// Paints the bench at the canvas origin and [pieces] on it, each piece
  /// cell [cell] dp wide (the board cell × `Tokens.trayPieceScale`).
  /// [hidden] leaves that slot's piece out (it is being dragged).
  /// [slotScale] scales a slot's piece about its center (deal pop-in).
  /// [bottomInset] keeps the pieces above the navigation bar.
  void paint(
    Canvas canvas,
    Size size, {
    required List<Piece?> pieces,
    required double cell,
    required double dpr,
    required Duration time,
    int? hidden,
    double bottomInset = 0,
    double Function(int slot)? slotScale,
  }) {
    _paintPlank(canvas, size);
    _paintPieces(
      canvas,
      size,
      pieces,
      cell,
      dpr,
      time,
      hidden,
      bottomInset,
      slotScale,
    );
  }

  void dispose() {
    _grain?.dispose();
    _grain = null;
  }

  void _paintPlank(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Wood: a slightly lighter, warmer upper half, darker toward the floor.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          [
            Color.lerp(Tokens.benchWood, Tokens.benchWoodLight, 0.45)!,
            Tokens.benchWood,
            Color.lerp(Tokens.benchWood, Tokens.bgDeep, 0.35)!,
          ],
          const [0, 0.35, 1],
        ),
    );
    // Grain: long, gently wavy `benchWoodLight` lines (seeded, cached).
    if (_grain == null || _grainSize != size) {
      _grain?.dispose();
      final rec = ui.PictureRecorder();
      final g = Canvas(rec);
      final rng = Rng(4242);
      for (var i = 0; i < 26; i++) {
        final y0 = rng.nextDouble() * size.height;
        final amp = 2 + rng.nextDouble() * 5;
        final freq = 0.004 + rng.nextDouble() * 0.01;
        final phase = rng.nextDouble() * 6.28;
        final path = Path()..moveTo(0, y0);
        for (var x = 0.0; x <= size.width; x += 8) {
          path.lineTo(x, y0 + math.sin(x * freq + phase) * amp);
        }
        g.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.6 + rng.nextDouble() * 1.4
            ..color = Tokens.benchWoodLight.withValues(
              alpha: 0.18 + 0.30 * rng.nextDouble(),
            ),
        );
      }
      _grain = rec.endRecording();
      _grainSize = size;
    }
    canvas.drawPicture(_grain!);
    // The lamp's warm light falls on the bench's left side (§6.2).
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width * 0.05, 0),
          size.width * 0.75,
          [
            Tokens.lampWarm.withValues(alpha: 0.30),
            Tokens.lampWarm.withValues(alpha: 0),
          ],
        ),
    );
    // Brass strip along the top edge, lit from the left.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, Tokens.brassStrip),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(size.width, 0),
          [
            Tokens.gold,
            Tokens.goldDeep,
            Color.lerp(Tokens.goldDeep, Tokens.benchWood, 0.3)!,
          ],
          const [0, 0.35, 1],
        ),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, Tokens.brassStrip, size.width, 2),
      Paint()..color = Tokens.bgDeep.withValues(alpha: 0.45),
    );
  }

  void _paintPieces(
    Canvas canvas,
    Size size,
    List<Piece?> pieces,
    double cell,
    double dpr,
    Duration time,
    int? hidden,
    double bottomInset,
    double Function(int slot)? slotScale,
  ) {
    final cells = <AtlasCell>[];
    final prisms = <(Rect, int)>[];
    const gap = trayGap;
    for (final (slot, piece) in pieces.indexed) {
      if (piece == null || slot == hidden) continue;
      final shape = piece.shape;
      final k = slotScale?.call(slot) ?? 1;
      if (k <= 0) continue;
      final origin = pieceOrigin(
        slot,
        shape,
        size,
        cell,
        bottomInset: bottomInset,
      );
      final center =
          origin +
          Offset(
            (shape.width * cell + (shape.width - 1) * gap) / 2,
            (shape.height * cell + (shape.height - 1) * gap) / 2,
          );
      for (final o in shape.cells) {
        final full = Rect.fromLTWH(
          origin.dx + o.col * (cell + gap),
          origin.dy + o.row * (cell + gap),
          cell,
          cell,
        );
        final rect = k == 1
            ? full
            : Rect.fromCenter(
                center: center + (full.center - center) * k,
                width: cell,
                height: cell,
              );
        if (piece.isPrism) {
          prisms.add((
            Rect.fromCenter(
              center: rect.center,
              width: cell * k,
              height: cell * k,
            ),
            slot,
          ));
        } else {
          cells.add(
            AtlasCell(
              rect,
              piece.color!,
              BlockSkin.variantFor(o.row, o.col, slot + 1),
              scale: k,
            ),
          );
        }
      }
    }
    SkinAtlasCache.instance.get(skin, (cell * dpr).round()).draw(canvas, cells);
    for (final (rect, slot) in prisms) {
      PrismPieceRenderer.instance?.paint(
        canvas,
        rect,
        time: time,
        key: ('tray', slot),
      );
    }
  }
}

/// The workbench as a Flutter widget (scenes); the game uses the Flame
/// `TrayComponent` with the same [WorkbenchRenderer].
class Workbench extends StatefulWidget {
  const Workbench({
    required this.pieces,
    required this.cell,
    this.height,
    super.key,
  });

  /// The 3 tray slots, left to right (null = empty).
  final List<Piece?> pieces;

  /// The board's cell size; tray pieces are drawn at
  /// `Tokens.trayPieceScale` of it.
  final double cell;

  /// Defaults to the §6.2 tray height (24% of the screen).
  final double? height;

  @override
  State<Workbench> createState() => _WorkbenchState();
}

class _WorkbenchState extends State<Workbench>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((e) => setState(() => _elapsed = e));
  Duration _elapsed = Duration.zero;
  final WorkbenchRenderer _renderer = WorkbenchRenderer();

  @override
  void initState() {
    super.initState();
    if (!SceneClock.isFrozen) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _renderer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h =
        widget.height ?? MediaQuery.sizeOf(context).height * Tokens.trayHeight;
    return SizedBox(
      height: h,
      width: double.infinity,
      child: CustomPaint(
        painter: _WorkbenchPainter(
          _renderer,
          widget.pieces,
          widget.cell * Tokens.trayPieceScale,
          MediaQuery.devicePixelRatioOf(context),
          SceneClock.now(_elapsed),
        ),
      ),
    );
  }
}

class _WorkbenchPainter extends CustomPainter {
  _WorkbenchPainter(this.renderer, this.pieces, this.cell, this.dpr, this.time);

  final WorkbenchRenderer renderer;
  final List<Piece?> pieces;
  final double cell;
  final double dpr;
  final Duration time;

  @override
  void paint(Canvas canvas, Size size) => renderer.paint(
    canvas,
    size,
    pieces: pieces,
    cell: cell,
    dpr: dpr,
    time: time,
  );

  @override
  bool shouldRepaint(_WorkbenchPainter old) =>
      old.time != time ||
      old.pieces != pieces ||
      old.cell != cell ||
      old.dpr != dpr;
}
