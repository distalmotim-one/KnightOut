import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:knightout/board/board_geometry.dart';
import 'package:knightout/board/kosal_pieces.dart';
import 'package:knightout/board/motion.dart';
import 'package:knightout/engine/engine.dart';

/// Target marker kinds in [BoardScene.targets].
abstract final class TargetKind {
  static const int none = 0;

  /// Empty destination: centred dot.
  static const int move = 1;

  /// Occupied destination (a capture, or the rook when castling): inset ring.
  static const int occupied = 2;
}

/// A piece travelling from [from] (in cell units, so it survives a resize)
/// to the centre of square [to].
final class Glide {
  const Glide(this.code, this.from, this.to);

  final int code;
  final Offset from;
  final int to;
}

/// Everything the board layers draw, mutated in place by the board state.
///
/// Each layer repaints through its own listenable, so a change only costs
/// the layers that show it (see `CLAUDE.md`, 120 FPS guidelines).
final class BoardScene {
  BoardGeometry geometry = const BoardGeometry(cell: 0);
  double devicePixelRatio = 1;

  /// Pieces rasterized at the static size, or null while loading.
  PieceImages? images;

  /// The displayed position (engine piece codes).
  final Int8List position = Int8List(Square.count);

  // Markers layer.
  int selected = -1;
  final Uint8List targets = Uint8List(Square.count);
  int lastFrom = -1;
  int lastTo = -1;
  int checkSquare = -1;

  /// Legal destination under a dragged piece.
  int hover = -1;

  // Pieces layer.

  /// 1 where the motion layer draws the square's piece instead.
  final Uint8List hidden = Uint8List(Square.count);

  /// Square whose piece is drawn faded while it is being dragged.
  int ghost = -1;

  // Motion layer.
  final List<Glide> glides = [];

  /// A captured piece fading out under the piece gliding onto it.
  int fadeCode = 0;
  int fadeSquare = -1;

  /// Square held under the finger, drawn lifted, or -1.
  int liftSquare = -1;

  /// Where the dragged piece is (cell units), or null when not dragging.
  Offset? dragUnits;

  /// Scale and upward offset (in squares) of the dragged piece.
  double dragScale = 1;
  double dragLift = 0;

  /// The forge in progress at [forgeSquare] (or -1).
  int forgeSquare = -1;
  int forgePawn = 0;
  int forgeKnight = 0;
  final ForgeFrame forgeFrame = ForgeFrame();

  /// Logical size of a piece drawn at rest.
  double get pieceExtent => images == null
      ? geometry.cell * pieceScale
      : images!.pixels / devicePixelRatio;

  void clearMotion() {
    glides.clear();
    fadeCode = 0;
    fadeSquare = -1;
    forgeSquare = -1;
    hidden.fillRange(0, Square.count, 0);
  }

  void clearInteraction() {
    selected = -1;
    targets.fillRange(0, Square.count, TargetKind.none);
    hover = -1;
    ghost = -1;
    liftSquare = -1;
    dragUnits = null;
  }
}
