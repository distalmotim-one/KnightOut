import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:knightout/board/board_geometry.dart';
import 'package:knightout/board/board_palette.dart';
import 'package:knightout/board/kosal_pieces.dart';
import 'package:knightout/engine/engine.dart';

/// Queen / Rook / Bishop / Knight choice for a quiet pawn move onto the back
/// rank, stacked on the promotion file from the promotion square towards
/// the centre of the board. Tapping outside cancels.
class PromotionPicker extends StatelessWidget {
  const PromotionPicker({
    super.key,
    required this.geometry,
    required this.square,
    required this.side,
    required this.pieceSet,
    required this.palette,
    required this.onSelected,
    required this.onCancel,
  });

  final BoardGeometry geometry;

  /// The promotion square.
  final int square;

  /// The promoting side: the choices are drawn in its colour.
  final Side side;
  final PieceSet pieceSet;
  final BoardPalette palette;
  final ValueChanged<PieceKind> onSelected;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final cell = geometry.cell;
    final column = geometry.columnOf(square);
    final row = geometry.rowOf(square);
    final step = row < Square.ranks ~/ 2 ? 1 : -1;
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onCancel,
            child: ColoredBox(color: palette.surface.withValues(alpha: 0.62)),
          ),
        ),
        for (final (index, kind) in PieceKind.promotionChoices.indexed)
          Positioned(
            left: column * cell,
            top: (row + step * index) * cell,
            width: cell,
            height: cell,
            child: Semantics(
              button: true,
              label: 'Promote to ${kind.name}',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelected(kind),
                child: CustomPaint(
                  painter: _ChoicePainter(
                    code: Piece(side, kind).code,
                    pieceSet: pieceSet,
                    palette: palette,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ChoicePainter extends CustomPainter {
  _ChoicePainter({
    required this.code,
    required this.pieceSet,
    required this.palette,
  });

  final int code;
  final PieceSet pieceSet;
  final BoardPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1;
    canvas
      ..drawCircle(center, radius, Paint()..color = palette.frame)
      ..drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.5, size.shortestSide * 0.03)
          ..color = palette.squareLight,
      );
    final extent = size.shortestSide * 0.8;
    pieceSet.paintVector(
      canvas,
      code,
      Rect.fromCenter(center: center, width: extent, height: extent),
    );
  }

  @override
  bool shouldRepaint(_ChoicePainter oldDelegate) =>
      oldDelegate.code != code ||
      oldDelegate.pieceSet != pieceSet ||
      oldDelegate.palette != palette;
}
