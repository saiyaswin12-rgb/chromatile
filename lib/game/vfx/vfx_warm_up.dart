import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../core/engine/game_engine.dart';
import '../../core/engine/game_state.dart';
import '../../core/model/board_state.dart';
import '../../core/model/chroma_color.dart';
import '../../core/model/piece.dart';
import '../../core/model/piece_shape.dart';
import '../../core/model/tray.dart';
import '../../theme/motion.dart';
import '../../theme/tokens.dart';
import '../board/board_renderer.dart';
import '../game_layout.dart';
import '../game_over_sequence.dart';
import '../meter/prism_meter_renderer.dart';
import '../streak/combo_badge.dart';
import '../streak/streak_display.dart';
import '../tray/workbench.dart';
import 'event_player.dart';
import 'event_timeline.dart';
import 'float_text.dart';
import 'particles.dart';

/// Draws every effect once, off-screen, while the game loads (§4.9: "all
/// shaders are precompiled"), so the first line clear, the first Gem
/// Fusion and Prism Clear (S19), the first Gem Burst (S20), the first
/// floating text of each size, NEW BEST and the game-over grey do not
/// stall a visible frame. S18 measured 41–66 ms raster spikes on the
/// first use of each on the web profile build (D048).
abstract final class VfxWarmUp {
  static bool _done = false;

  /// Runs once per process, at the screen [layout] (atlas sizes match).
  static void run(GameScreenLayout layout, double dpr) {
    if (_done) return;
    _done = true;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // A real 2-line, purity-7 clear: clearing cells, flashes, the odd-cell
    // flash, beams, shards, sparks and the "+N 7/8 7/8" text.
    final state = GameState.start(
      board: BoardState.fromAscii('''
        .......T
        .......T
        .......T
        .......T
        .......T
        .......T
        .......T
        RRRRRRT.
      '''),
      tray: Tray(const [Piece(PieceShape.mono, ChromaColor.ember), null, null]),
      seed: 1,
    );
    final (_, result) = GameEngine().place(state, TraySlot.left, 7, 7);
    // A Prism Clear (spectral beam, rainbow shards, PRISM ×4) that also
    // fuses a Gem in row 5 (slide, flash, pop, ring).
    final prism = GameState.start(
      board: BoardState.fromAscii('''
        ........
        ........
        ........
        ........
        ........
        AA......
        A.......
        TTTTTTT.
      '''),
      tray: Tray(const [
        Piece(PieceShape.mono, ChromaColor.tide),
        Piece(PieceShape.mono, ChromaColor.amber),
        null,
      ]),
      seed: 1,
    );
    final (afterPrism, prismResult) = GameEngine().place(
      prism,
      TraySlot.left,
      7,
      7,
    );
    final (_, fusionResult) = GameEngine().place(
      afterPrism,
      TraySlot.middle,
      6,
      1,
    );
    final particles = ParticleSystem(capacity: 160);
    final player = EventPlayer(particles: particles, layout: () => layout)
      ..haptics.enabled = false
      ..play(EventTimeline.build(result))
      ..play(EventTimeline.build(prismResult))
      ..play(EventTimeline.build(fusionResult))
      ..play(EventTimeline.newBest());
    // Cross the 70 ms freeze, then draw the beams, the pop and the ring.
    for (final t in const [0.13, 0.08, 0.12, 0.08]) {
      player.update(t);
      canvas
        ..save()
        ..translate(layout.board.left, layout.board.top);
      player.paintBoardEffects(canvas, layout.boardLayout, dpr);
      canvas.restore();
      particles.paint(canvas);
      player.paintOverParticles(canvas);
      player.paintTexts(canvas);
    }

    // A Gem Burst (S20): the crystal until it bursts, its swell and
    // flash, the 4 beams above the particles, and the sparks.
    final burst = GameState.start(
      board: BoardState.fromAscii('''
        ........
        ........
        ........
        ........
        ........
        ........
        tt......
        ttRRRRR.
      '''),
      tray: Tray(const [Piece(PieceShape.mono, ChromaColor.ember), null, null]),
      seed: 1,
    );
    final (_, burstResult) = GameEngine().place(burst, TraySlot.left, 7, 7);
    final burstPlayer = EventPlayer(particles: particles, layout: () => layout)
      ..haptics.enabled = false
      ..play(EventTimeline.build(burstResult));
    for (final t in const [0.30, 0.16, 0.05, 0.05]) {
      burstPlayer.update(t);
      canvas
        ..save()
        ..translate(layout.board.left, layout.board.top);
      burstPlayer.paintBoardEffects(
        canvas,
        layout.boardLayout,
        dpr,
        time: const Duration(milliseconds: 500),
      );
      canvas.restore();
      particles.paint(canvas);
      burstPlayer.paintOverParticles(canvas);
    }
    // S24b: the "CHAIN ×2" and "CHAIN ×3" callouts (layout, glyphs, the
    // flash layer) at their first two sizes.
    for (final depth in const [2, 3]) {
      FloatText.paintChain(
        canvas,
        ChainTextCue(
          depth: depth,
          start: Duration.zero,
          until: Motion.chainText,
          row: 3,
          col: 3,
          color: ChromaColor.verdant,
        ),
        layout.board.center,
        0.05,
        screenWidth: layout.screen.width,
      );
    }

    // The Prism loop (S21): the meter's sparks, fill, ping and discharge,
    // the Prism Piece's arrival with its dust, the recolor wave with the
    // melting crystal, the Pristine light, shockwave and lettering.
    final loop = EventTimeline(
      meter: const MeterCue(
        facetsBefore: 2,
        facetsAfter: 0,
        filled: true,
        sparks: [
          SparkCue(source: (4, 3.5), start: Duration.zero, facet: 2),
          SparkCue(
            source: (2, 2),
            start: Duration.zero,
            facet: 1,
            color: ChromaColor.amber,
          ),
        ],
        discharge: Duration(milliseconds: 300),
        dischargeSlot: 2,
      ),
      arrivals: const [ArrivalCue(2, Duration.zero)],
      recolor: const RecolorCue(
        row: 4,
        col: 3,
        color: ChromaColor.tide,
        start: Duration.zero,
        cells: [RecolorCell(2, ChromaColor.ember, 0)],
      ),
      pristines: const [PristineCue(Duration.zero)],
      end: const Duration(seconds: 2),
    );
    final loopPlayer = EventPlayer(particles: particles, layout: () => layout)
      ..haptics.enabled = false
      ..play(loop);
    for (final t in const [0.03, 0.05, 0.2, 0.1, 0.3]) {
      loopPlayer.update(t);
      canvas
        ..save()
        ..translate(layout.board.left, layout.board.top);
      loopPlayer.paintBoardEffects(
        canvas,
        layout.boardLayout,
        dpr,
        time: const Duration(milliseconds: 500),
      );
      canvas.restore();
      particles.paint(canvas);
      loopPlayer
        ..paintOverParticles(canvas, time: const Duration(milliseconds: 500))
        ..paintTexts(canvas);
      PrismMeterRenderer.paint(
        canvas,
        PrismMeterGeometry.of(layout),
        loopPlayer.meterView(facets: 2, charged: false),
        time: const Duration(milliseconds: 500),
      );
    }
    PrismMeterRenderer.paint(
      canvas,
      PrismMeterGeometry.of(layout),
      const MeterView(fills: [1, 1, 0.5], pings: [-1, -1, 0.3], charged: 1),
      time: Duration.zero,
    );

    // The board and tray paths the S18 bench found compiling on first use:
    // squashing blocks (scaled atlas cells), gems, ice and stone, and the
    // tray with a popping-in piece and the Prism Piece.
    final board = BoardRenderer(layout.boardLayout);
    canvas
      ..save()
      ..translate(layout.board.left, layout.board.top);
    // The streak rim (S22): the gold glow, the ember fire, the badge
    // punching in and breaking apart.
    board.paint(
      canvas,
      BoardState.fromAscii('''
        RA..ttIS
        VT..ttsO
        oo..RAVT
        oo......
        ........
        ..rr..aa
        ..rr..aa
        TVOA.AV.
      '''),
      time: const Duration(milliseconds: 500),
      dpr: dpr,
      cellScale: (r, c) => 0.9,
      danger: 0.5,
      rimIntensity: 1,
      rimFire: 1,
      rimHeat: 0.5,
    );
    canvas.restore();
    board.dispose();
    final bench = WorkbenchRenderer();
    canvas
      ..save()
      ..translate(layout.tray.left, layout.tray.top);
    bench.paint(
      canvas,
      layout.tray.size,
      pieces: const [
        Piece(PieceShape.l4C, ChromaColor.ember),
        Piece.prism(),
        Piece(PieceShape.o2, ChromaColor.tide),
      ],
      cell: layout.trayCell,
      dpr: dpr,
      time: const Duration(milliseconds: 500),
      slotScale: (slot) => slot == 0 ? 0.5 : 1,
      bottomInset: layout.trayInset,
    );
    canvas.restore();
    bench.dispose();

    // The other score text sizes and NEW BEST on their own.
    for (final size in ScoreTextSize.values) {
      FloatText.paintScore(
        canvas,
        ScoreTextCue(
          points: 1234567890,
          start: Duration.zero,
          row: 4,
          col: 4,
          color: ChromaColor.tide,
          size: size,
          tags: const [PurityTag(6, ChromaColor.verdant)],
        ),
        layout.board.center,
        0.4,
        screenWidth: layout.screen.width,
      );
    }
    FloatText.paintNewBest(canvas, layout.board.center, 0.5);
    for (final view in const [
      ComboBadgeView(streak: 3, scale: 1.2, punch: 0.5),
      ComboBadgeView(streak: 5, scale: 1),
      ComboBadgeView(streak: 5, scale: 1, breakT: 0.05),
      ComboBadgeView(streak: 5, scale: 1, breakT: 0.3),
    ]) {
      ComboBadge.paint(
        canvas,
        view,
        ComboBadge.centerFor(layout),
        cell: layout.cell,
      );
    }

    // The game-over grey layer.
    canvas
      ..saveLayer(
        layout.board,
        Paint()
          ..colorFilter = GameOverSequence.saturationFilter(
            0.5,
            brightness: 0.9,
          ),
      )
      ..drawRect(layout.board, Paint()..color = Tokens.boardSlab)
      ..restore();

    final w = layout.screen.width.ceil().clamp(1, 1200);
    final h = layout.screen.height.ceil().clamp(1, 2600);
    recorder.endRecording().toImageSync(w, h).dispose();
  }
}
