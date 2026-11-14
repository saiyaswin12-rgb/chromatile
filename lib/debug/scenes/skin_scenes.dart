import 'package:flutter/widgets.dart';

import '../../core/model/chroma_color.dart';
import '../../theme/skins/block_skin.dart';
import '../../theme/skins/candy_glass.dart';
import '../../theme/skins/skin_atlas.dart';
import '../../theme/tokens.dart';
import '../../theme/typography.dart';
import '../../ui/kit/sky_background.dart';

/// Paints blocks from the shared [SkinAtlasCache] at this screen's pixel
/// density (scenes only; the game board draws with `SkinAtlas` directly).
class _BlocksPainter extends CustomPainter {
  _BlocksPainter(this.skin, this.cells, this.cellSize, this.dpr, this.glyphs);

  final BlockSkin skin;
  final List<AtlasCell> cells;
  final double cellSize;
  final double dpr;
  final bool glyphs;

  @override
  void paint(Canvas canvas, Size size) {
    final atlas = SkinAtlasCache.instance.get(
      skin,
      (cellSize * dpr).round(),
      glyphs: glyphs,
    );
    atlas.draw(canvas, cells);
  }

  @override
  bool shouldRepaint(_BlocksPainter old) =>
      old.cells != cells || old.dpr != dpr || old.glyphs != glyphs;
}

/// A grid of [rows] colors × [variants] variants at cell size [s].
Widget _swatchGrid(
  BuildContext context,
  double s, {
  required int variants,
  required bool glyphs,
}) {
  const gap = Tokens.cellGap;
  final cells = <AtlasCell>[
    for (final color in ChromaColor.values)
      for (var v = 0; v < variants; v++)
        AtlasCell(
          Rect.fromLTWH(v * (s + gap), color.index * (s + gap), s, s),
          color,
          v,
        ),
  ];
  final width = variants * s + (variants - 1) * gap;
  final height = ChromaColor.values.length * s + 4 * gap;
  return SizedBox(
    width: width,
    height: height,
    child: CustomPaint(
      painter: _BlocksPainter(
        const CandyGlass(),
        cells,
        s,
        MediaQuery.devicePixelRatioOf(context),
        glyphs,
      ),
    ),
  );
}

/// Scene `skin_candyGlass` (S09): every color at 24, 36 and 48 dp, glyphs
/// off (left) and on (right), each column a different hand-blown variant,
/// on the slab color so the cast light shows.
class SkinCandyGlassScene extends StatelessWidget {
  const SkinCandyGlassScene({super.key});

  @override
  Widget build(BuildContext context) {
    Widget section(String label, double s, int variants) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Typography.caption),
          const SizedBox(height: 6),
          Row(
            spacing: 16,
            children: [
              _swatchGrid(context, s, variants: variants, glyphs: false),
              _swatchGrid(context, s, variants: variants, glyphs: true),
            ],
          ),
        ],
      ),
    );
    return ColoredBox(
      color: Tokens.boardSlab,
      child: FittedBox(
        child: SizedBox(
          width: 360,
          height: 800,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Candied Glass',
                  style: Typography.displayBold.copyWith(fontSize: 20),
                ),
                const SizedBox(height: 12),
                section('48 dp · variants 0–2 · glyphs off / on', 48, 3),
                section('36 dp · variants 0–3 · glyphs off / on', 36, 4),
                section('24 dp · variants 0–3 · glyphs off / on', 24, 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Scene `blocks_on_sky` (S09): a mid-game cluster of blocks on a plain
/// slab over the Living Sky, to judge the glass in its real surroundings
/// (the full board look is S11).
class BlocksOnSkyScene extends StatelessWidget {
  const BlocksOnSkyScene({super.key});

  /// `R/A/V/T/O` = ember/amber/verdant/tide/orchid, `.` empty.
  static const List<String> layout = [
    '........',
    '.RR.....',
    '.RRA..TT',
    '..AAA.TT',
    'V..A.OO.',
    'VV...OO.',
    'VVTT..R.',
    '.TTA.RRR',
  ];

  static const Map<String, ChromaColor> _colors = {
    'R': ChromaColor.ember,
    'A': ChromaColor.amber,
    'V': ChromaColor.verdant,
    'T': ChromaColor.tide,
    'O': ChromaColor.orchid,
  };

  @override
  Widget build(BuildContext context) {
    const board = 324.0;
    const pad = 12.0;
    const gap = Tokens.cellGap;
    const s = (board - 2 * pad - 7 * gap) / 8;
    final cells = <AtlasCell>[
      for (var r = 0; r < 8; r++)
        for (var c = 0; c < 8; c++)
          if (_colors[layout[r][c]] case final color?)
            AtlasCell(
              Rect.fromLTWH(pad + c * (s + gap), pad + r * (s + gap), s, s),
              color,
              // A stand-in placementId per 2×2 area, for variant variety.
              BlockSkin.variantFor(r, c, 1 + (r ~/ 2) * 4 + c ~/ 2),
            ),
    ];
    return SkyBackground(
      child: Center(
        child: Container(
          width: board,
          height: board,
          decoration: BoxDecoration(
            color: Tokens.boardSlab,
            borderRadius: BorderRadius.circular(Tokens.boardRadius),
          ),
          child: CustomPaint(
            painter: _BlocksPainter(
              const CandyGlass(),
              cells,
              s,
              MediaQuery.devicePixelRatioOf(context),
              false,
            ),
          ),
        ),
      ),
    );
  }
}
