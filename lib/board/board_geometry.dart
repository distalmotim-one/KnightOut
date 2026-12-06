import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:knightout/engine/engine.dart';

/// Maps engine squares to board-local logical pixels for the 6×8 board.
///
/// Squares are exact squares of side [cell]. White's back rank is at the
/// bottom unless [flipped]. Positions in "cell units" (one unit per square)
/// survive a resize, so motion state is stored in those.
@immutable
final class BoardGeometry {
  const BoardGeometry({required this.cell, this.flipped = false});

  /// Side of one square, in logical pixels.
  final double cell;

  /// Whether Black's back rank is at the bottom.
  final bool flipped;

  Size get size => Size(cell * Square.files, cell * Square.ranks);

  /// Visual column of [square], 0 at the left.
  int columnOf(int square) {
    final file = Square.fileOf(square);
    return flipped ? Square.files - 1 - file : file;
  }

  /// Visual row of [square], 0 at the top.
  int rowOf(int square) {
    final rank = Square.rankOf(square);
    return flipped ? rank : Square.ranks - 1 - rank;
  }

  /// The square drawn at visual ([column], [row]).
  int squareAtCell(int column, int row) => Square.at(
    flipped ? Square.files - 1 - column : column,
    flipped ? row : Square.ranks - 1 - row,
  );

  Rect rectOf(int square) =>
      Rect.fromLTWH(columnOf(square) * cell, rowOf(square) * cell, cell, cell);

  /// Centre of [square] in cell units.
  Offset centerUnits(int square) =>
      Offset(columnOf(square) + 0.5, rowOf(square) + 0.5);

  /// Centre of [square] in logical pixels.
  Offset centerOf(int square) => centerUnits(square) * cell;

  /// Converts a board-local pixel position to cell units.
  Offset toUnits(Offset point) => point / cell;

  /// The square under [point] (board-local pixels), or -1 off the board.
  int squareAt(Offset point) {
    final column = (point.dx / cell).floor();
    final row = (point.dy / cell).floor();
    if (column < 0 || column >= Square.files) return -1;
    if (row < 0 || row >= Square.ranks) return -1;
    return squareAtCell(column, row);
  }

  @override
  bool operator ==(Object other) =>
      other is BoardGeometry && other.cell == cell && other.flipped == flipped;

  @override
  int get hashCode => Object.hash(cell, flipped);
}
