import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/painting.dart';

import '../theme/tokens.dart';
import 'board/board_layout.dart';

/// Where the regions of the game screen go (BUILD_PLAN §6.2), in screen
/// coordinates, for a screen of [screen] with system [insets]:
///
/// - [hud]: the top 12% of the height, below the status bar;
/// - [tray]: the bottom 24% of the height, plus the navigation bar inset
///   (the wood runs under it; the pieces stay above it, [trayInset]);
/// - [powerUps]: the row of 4 power-up circles just above the tray. It is
///   reserved even while hidden (until S40), so the board does not move
///   when power-ups arrive;
/// - [board]: centered in the space between the HUD and the power-up row,
///   `screen width − 2 × boardMargin` wide (≤ `boardMaxWidth`), shrunk to
///   fit that space on short screens.
@immutable
final class GameScreenLayout {
  const GameScreenLayout._({
    required this.screen,
    required this.hud,
    required this.board,
    required this.boardLayout,
    required this.powerUps,
    required this.tray,
    required this.trayInset,
    required this.leftHanded,
  });

  factory GameScreenLayout.compute(
    Size screen, {
    EdgeInsets insets = EdgeInsets.zero,
    bool leftHanded = false,
  }) {
    final w = screen.width;
    final h = screen.height;
    final hud = Rect.fromLTWH(0, insets.top, w, h * Tokens.hudHeight);
    final trayHeight = h * Tokens.trayHeight + insets.bottom;
    final tray = Rect.fromLTWH(0, h - trayHeight, w, trayHeight);
    final powerUps = Rect.fromLTWH(
      0,
      tray.top - powerUpRowHeight,
      w,
      powerUpRowHeight,
    );
    final free = powerUps.top - hud.bottom;
    final size = math.max(
      0.0,
      math.min(BoardLayout.sizeFor(w), free - 2 * minBoardGap),
    );
    final board = Rect.fromCenter(
      center: Offset(w / 2, hud.bottom + free / 2),
      width: size,
      height: size,
    );
    return GameScreenLayout._(
      screen: screen,
      hud: hud,
      board: board,
      boardLayout: BoardLayout.ofSize(size),
      powerUps: powerUps,
      tray: tray,
      trayInset: insets.bottom,
      leftHanded: leftHanded,
    );
  }

  /// Height reserved for the power-up row: 40 dp circles with a count badge
  /// and breathing room (not a spec value, D044).
  static const double powerUpRowHeight = 56;

  /// The least space kept between the board and the HUD or power-up row,
  /// dp (room for the Prism Meter arc on the board's top edge).
  static const double minBoardGap = 10;

  final Size screen;
  final Rect hud;
  final Rect board;
  final BoardLayout boardLayout;
  final Rect powerUps;
  final Rect tray;

  /// The part of [tray] under the navigation bar, dp.
  final double trayInset;

  /// Mirrors the HUD (§6.2); the tray stays as it is.
  final bool leftHanded;

  /// A board cell, dp.
  double get cell => boardLayout.cell;

  /// A tray piece cell, dp (§6.2: pieces at 0.62 scale).
  double get trayCell => cell * Tokens.trayPieceScale;

  @override
  bool operator ==(Object other) =>
      other is GameScreenLayout &&
      other.screen == screen &&
      other.hud == hud &&
      other.tray == tray &&
      other.leftHanded == leftHanded;

  @override
  int get hashCode => Object.hash(screen, hud, tray, leftHanded);
}
