import 'package:knightout/engine/board_state.dart';
import 'package:material_ui/material_ui.dart';

/// Paints the static checkerboard layer of the 6×8 board.
///
/// Keep layers (squares, pieces, highlights, effects) in separate painters
/// wrapped in their own `RepaintBoundary` so animations repaint minimally.
class BoardPainter extends CustomPainter {
  const BoardPainter();

  static const Color _light = Color(0xFFD9C7A3);
  static const Color _dark = Color(0xFF7A5C3E);

  @override
  void paint(Canvas canvas, Size size) {
    final cell = Size(
      size.width / BoardState.files,
      size.height / BoardState.ranks,
    );
    final paint = Paint();
    for (var rank = 0; rank < BoardState.ranks; rank++) {
      for (var file = 0; file < BoardState.files; file++) {
        paint.color = (file + rank).isEven ? _dark : _light;
        // Rank 0 (White's back rank) is drawn at the bottom.
        final top = (BoardState.ranks - 1 - rank) * cell.height;
        canvas.drawRect(
          Rect.fromLTWH(file * cell.width, top, cell.width, cell.height),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(BoardPainter oldDelegate) => false;
}
