import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../core/config/game_config.dart';
import '../../core/engine/game_event.dart';
import '../../core/gen/rng.dart';
import '../../core/model/board_state.dart';
import '../../core/model/cell.dart';
import '../../core/model/chroma_color.dart';
import '../../theme/motion.dart';
import '../../theme/skins/block_skin.dart';
import '../../theme/skins/candy_glass.dart';
import '../../theme/skins/skin_atlas.dart';
import '../../theme/tokens.dart';
import '../vfx/caustic_overlay.dart';
import '../vfx/gem_renderer.dart';
import '../vfx/rim_fire.dart';
import 'board_layout.dart';
import 'board_preview.dart';
import 'special_cells.dart';

/// Draws the board (BUILD_PLAN §3.6, §3.5, §3.4) from a core [BoardState]:
/// the slab and its surroundings, the cells, the gems and the placement
/// preview. Layer order (§9.3: sky → glow → slab → wells → blocks):
/// baked base (outer `bgGlow` halo, slab with sheen, tool-mark scratches,
/// `lampWarm` wash, empty wells) → rim light (live: streak intensity) →
/// ice and stone → blocks (atlas, under then body) → caustic → gems → ice
/// fog → preview.
final class BoardRenderer {
  BoardRenderer(this.layout, {this.skin = const CandyGlass()});

  final BoardLayout layout;
  final BlockSkin skin;

  ui.Image? _base;
  double _baseDpr = 0;

  /// The baked base extends this far beyond the board for the halo, dp.
  static const double haloMargin = Tokens.boardGlowSize * 1.4;

  /// Paints [board] at [time] with the board's top-left at the canvas
  /// origin. [rimIntensity] (0–1) is the streak-driven rim light (§4.4).
  /// [rimFire] (0–1) is the ember-fire flow at streak 4+ and [rimHeat]
  /// (1 → 0) reddens the rim while a broken streak cools (S22).
  /// [cellScale] scales a block about its center (placement squash);
  /// [overBlocks] paints above the blocks, gems and ice but under the
  /// preview (the clearing cells of the EventPlayer).
  void paint(
    Canvas canvas,
    BoardState board, {
    required Duration time,
    required double dpr,
    double rimIntensity = 0,
    double rimFire = 0,
    double rimHeat = 1,
    BoardPreview? preview,
    double previewOpacity = 1,
    bool glyphs = false,
    double Function(int row, int col)? cellScale,
    double? Function(int gemId)? gemScale,
    void Function(Canvas canvas)? overBlocks,
    double danger = 0,
  }) {
    _paintBase(canvas, dpr);
    _paintRim(canvas, rimIntensity, rimHeat);
    if (rimFire > 0) {
      RimFire.instance?.paint(
        canvas,
        _slab,
        cell: layout.cell,
        level: rimFire,
        heat: rimHeat,
        time: time,
        key: this,
      );
    }
    if (danger > 0) _paintDanger(canvas, board, danger);

    final s = layout.cell;
    final blocks = <AtlasCell>[];
    final specials = <(CellKind, Rect, int)>[];
    final outlines = Path();
    final ice = <(Rect, int)>[];
    for (var r = 0; r < GameConfig.boardSize; r++) {
      for (var c = 0; c < GameConfig.boardSize; c++) {
        final cell = board.cellAt(r, c);
        final rect = layout.cellRect(r, c);
        switch (cell.kind) {
          case CellKind.block:
            final variant = BlockSkin.variantFor(r, c, cell.placementId ?? 0);
            blocks.add(
              AtlasCell(
                rect,
                cell.color!,
                variant,
                scale: cellScale?.call(r, c) ?? 1,
              ),
            );
            outlines.addRRect(
              skin.variant(cell.color!, variant).shape(s, rect.topLeft),
            );
          case CellKind.ice:
            specials.add((CellKind.ice, rect, (r + c) % 2));
            ice.add((rect, r * 8 + c));
          case CellKind.stone || CellKind.stoneCracked:
            specials.add((cell.kind, rect, (r * 3 + c) % 2));
          case CellKind.empty || CellKind.gem:
            break;
        }
      }
    }

    SpecialCellAtlas.forCellPx((s * dpr).round()).draw(canvas, specials);
    SkinAtlasCache.instance
        .get(skin, (s * dpr).round(), glyphs: glyphs)
        .draw(canvas, blocks);
    CausticOverlay.instance?.paint(
      canvas,
      origin: layout.origin,
      pitch: layout.pitch,
      cell: s,
      blocks: outlines,
      time: time,
      key: this,
    );
    for (final gem in board.gems) {
      // A forming gem (§4.3 Gem Fusion) is hidden, then pops in scaled.
      final scale = gemScale?.call(gem.id) ?? 1;
      if (scale <= 0) continue;
      final rect = layout.gemRect(gem);
      GemRenderer.instance?.paint(
        canvas,
        scale == 1
            ? rect
            : Rect.fromCenter(
                center: rect.center,
                width: rect.width * scale,
                height: rect.height * scale,
              ),
        gem.color,
        time: time,
        gemId: gem.id,
      );
    }
    for (final (rect, seed) in ice) {
      SpecialCellAtlas.paintIceFog(canvas, rect, time, seed);
    }
    overBlocks?.call(canvas);
    if (preview != null && previewOpacity > 0) {
      // The ghost lerps in (§4.1 snap preview): fade the whole preview.
      final fade = previewOpacity < 1;
      if (fade) {
        canvas.saveLayer(
          layout.bounds.inflate(Tokens.cellGap),
          Paint()
            ..color = const Color(0xFFFFFFFF).withValues(alpha: previewOpacity),
        );
      }
      _paintPreview(canvas, preview, time);
      if (fade) canvas.restore();
    }
  }

  // ── Baked base ────────────────────────────────────────────────────────

  void _paintBase(Canvas canvas, double dpr) {
    if (_base == null || _baseDpr != dpr) {
      _base?.dispose();
      _base = _bakeBase(dpr);
      _baseDpr = dpr;
    }
    final image = _base!;
    final dst = layout.bounds.inflate(haloMargin);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dst,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  RRect get _slab => RRect.fromRectAndRadius(
    layout.bounds,
    const Radius.circular(Tokens.boardRadius),
  );

  ui.Image _bakeBase(double dpr) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(dpr);
    canvas.translate(haloMargin, haloMargin);
    final size = layout.size;
    final slab = _slab;

    // Outer glow: a soft bgGlow halo so the board floats above the sky.
    canvas.drawRRect(
      slab,
      Paint()
        ..color = Tokens.bgGlow.withValues(alpha: Tokens.boardGlowAlpha)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.outer,
          Tokens.boardGlowSize * 0.57735 + 0.5,
        ),
    );

    // The slab: polished obsidian, its top 6% lighter.
    final sheenTop = Color.lerp(
      Tokens.boardSlab,
      Tokens.textHigh,
      Tokens.boardSheen,
    )!;
    canvas.drawRRect(
      slab,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size),
          [sheenTop, Tokens.boardSlab, Tokens.boardSlab],
          const [0, 0.35, 1],
        ),
    );
    canvas.save();
    canvas.clipRRect(slab);

    // Worked surface: the lamp's warm wash from the top-left corner…
    canvas.drawRect(
      layout.bounds,
      Paint()
        ..shader = ui.Gradient.radial(Offset.zero, size * 0.95, [
          Tokens.lampWarm.withValues(alpha: Tokens.boardLampWashAlpha),
          Tokens.lampWarm.withValues(alpha: 0),
        ]),
    );
    // …and fine tool-mark scratches, seeded and static.
    final rng = Rng(28028);
    final scratch = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = Tokens.textHigh.withValues(alpha: Tokens.boardScratchAlpha);
    for (var i = 0; i < 46; i++) {
      final c = Offset(rng.nextDouble() * size, rng.nextDouble() * size);
      final r = size * (0.06 + 0.35 * rng.nextDouble());
      final start = rng.nextDouble() * 2 * math.pi;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        start,
        0.15 + 0.6 * rng.nextDouble(),
        false,
        scratch,
      );
    }

    // Empty wells: recessed, barely visible. The lit edge is the
    // bottom-right one (the lamp is top-left), in `cellWellEdge`.
    for (var r = 0; r < GameConfig.boardSize; r++) {
      for (var c = 0; c < GameConfig.boardSize; c++) {
        final well = RRect.fromRectAndRadius(
          layout.cellRect(r, c),
          Radius.circular(Tokens.cellRadius * layout.cell),
        );
        canvas.drawRRect(well, Paint()..color = Tokens.cellWell);
        canvas.drawRRect(
          well.deflate(Tokens.wellInnerShadow / 2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = Tokens.wellInnerShadow
            ..shader = ui.Gradient.linear(
              well.outerRect.topLeft,
              well.outerRect.bottomRight,
              [
                Tokens.bgDeep.withValues(alpha: 0.30),
                Tokens.cellWellEdge.withValues(alpha: 0.75),
              ],
            ),
        );
      }
    }
    canvas.restore();

    return recorder.endRecording().toImageSync(
      ((size + 2 * haloMargin) * dpr).ceil(),
      ((size + 2 * haloMargin) * dpr).ceil(),
    );
  }

  // ── Live layers ───────────────────────────────────────────────────────

  /// Rim light: a 2 dp stroke from `boardRim` to `gold` (20%, up to 100%
  /// with the streak) along the top edge, strongest at the top-left (§3.6,
  /// §4.4). As the streak grows the gold also spreads down the sides and a
  /// soft gold glow builds around the slab (D053); while a broken streak
  /// cools ([heat] < 1) the gold reddens as it fades.
  void _paintRim(Canvas canvas, double intensity, double heat) {
    final i = intensity.clamp(0.0, 1.0);
    final goldAmount =
        Motion.rimStreakFrom + (Motion.rimStreakTo - Motion.rimStreakFrom) * i;
    var gold = Tokens.gold;
    if (heat < 1) gold = Color.lerp(gold, RimFire.emberRed, (1 - heat) * 0.6)!;
    final top = Color.lerp(Tokens.boardRim, gold, goldAmount)!;
    final mid = Color.lerp(Tokens.boardRim, gold, goldAmount * i * 0.8)!;
    final bottom = Color.lerp(
      Tokens.boardRim.withValues(alpha: 0.7),
      gold,
      i * 0.45,
    )!;
    final ring = _slab.deflate(Tokens.rimWidth / 2);
    final shader = ui.Gradient.linear(
      Offset.zero,
      Offset(layout.size * 0.6, layout.size),
      [top, mid, bottom],
      const [0, 0.5, 1],
    );
    if (i > 0) {
      canvas.drawRRect(
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = Tokens.rimWidth * (2 + 3 * i)
          ..shader = shader
          ..color = const Color(0xFFFFFFFF)
              .withValues(alpha: (0.35 + 0.65 * i).clamp(0, 1))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 + 7 * i),
      );
    }
    canvas.drawRRect(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = Tokens.rimWidth
        ..shader = shader,
    );
  }

  // §4.5 danger state: the empty wells glow `danger` at up to
  // `Tokens.dangerWellAlpha`, scaled by [level] (0–1, the pulse).
  void _paintDanger(Canvas canvas, BoardState board, double level) {
    final paint = Paint()
      ..color = Tokens.danger.withValues(alpha: Tokens.dangerWellAlpha * level);
    final radius = Radius.circular(Tokens.cellRadius * layout.cell);
    for (var r = 0; r < GameConfig.boardSize; r++) {
      for (var c = 0; c < GameConfig.boardSize; c++) {
        if (!board.cellAt(r, c).isEmpty) continue;
        canvas.drawRRect(
          RRect.fromRectAndRadius(layout.cellRect(r, c), radius),
          paint,
        );
      }
    }
  }

  void _paintPreview(Canvas canvas, BoardPreview p, Duration time) {
    final t = time.inMicroseconds / 1e6;
    // Lines the move would complete: brighter (120% luminance) and tinted
    // toward their dominant color in proportion to their purity; a Prism
    // line shimmers with the full spectrum.
    for (final line in p.lines) {
      final cells = [
        for (var k = 0; k < GameConfig.boardSize; k++)
          line.axis == LineAxis.row
              ? layout.cellRect(line.index, k)
              : layout.cellRect(k, line.index),
      ];
      final bounds = cells.reduce((a, b) => a.expandToInclude(b));
      final band = RRect.fromRectAndRadius(
        bounds.inflate(Tokens.cellGap / 2),
        Radius.circular(Tokens.cellRadius * layout.cell),
      );
      canvas.drawRRect(
        band,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = Tokens.textHigh.withValues(
            alpha: (Tokens.previewLineLuminance - 1) * 0.6,
          ),
      );
      if (line.isPrism) {
        final shift = (t * 0.6) % 1;
        final along = line.axis == LineAxis.row
            ? Offset(bounds.width, 0)
            : Offset(0, bounds.height);
        final from = bounds.topLeft - along * shift;
        canvas.drawRRect(
          band,
          Paint()
            ..shader = ui.Gradient.linear(
              from,
              from + along * 2,
              [
                for (var k = 0; k < 2; k++)
                  for (final c in ChromaColor.values)
                    Tokens.swatch(c).glow.withValues(alpha: 0.42),
              ],
              [for (var k = 0; k < 10; k++) k / 9],
              TileMode.repeated,
            ),
        );
      } else if (line.dominantColor case final dominant?) {
        canvas.drawRRect(
          band,
          Paint()
            ..color = Tokens.swatch(dominant).glow
                .withValues(alpha: 0.32 * line.purity / GameConfig.boardSize),
        );
      }
    }

    // Ghost cells with a pulsing outline.
    final pulse = 0.5 + 0.5 * math.sin(2 * math.pi * t / _ghostPulseSeconds);
    for (final (r, c) in p.cells) {
      skin.paintGhost(canvas, layout.cellRect(r, c), p.color, pulse);
    }

    // The 2×2 Gem hint: a faint outline around cells that would fuse.
    for (final (r, c) in p.gemHints) {
      final rect = Rect.fromPoints(
        layout.cellRect(r, c).topLeft,
        layout.cellRect(r + 1, c + 1).bottomRight,
      ).inflate(Tokens.cellGap / 2);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(layout.cell * 0.3)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Tokens.swatch(p.color).glow
              .withValues(alpha: 0.30 + 0.25 * pulse),
      );
    }
  }

  /// Ghost outline pulse period. §3.6 says "pulsing" without a timing, so
  /// this is not a spec value (D040).
  static const double _ghostPulseSeconds = 1.2;

  /// Frees the baked base (call when the layout or skin goes away).
  void dispose() {
    _base?.dispose();
    _base = null;
  }
}
