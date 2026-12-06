import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/engine/board_state.dart';

void main() {
  group('BoardState', () {
    test('board is 6 files by 8 ranks', () {
      expect(BoardState.files, 6);
      expect(BoardState.ranks, 8);
    });

    test('initial setup has 24 pieces and no knights', () {
      final board = BoardState.initial();
      expect(board.pieceCount, 24);
      for (var r = 0; r < BoardState.ranks; r++) {
        for (var f = 0; f < BoardState.files; f++) {
          expect(board.pieceAt(f, r)?.type, isNot(PieceType.knight));
        }
      }
    });

    test('initial back ranks and pawns are placed correctly', () {
      final board = BoardState.initial();
      expect(
        board.pieceAt(3, 0),
        const Piece(PieceType.king, PieceColor.white),
      );
      expect(
        board.pieceAt(3, 7),
        const Piece(PieceType.king, PieceColor.black),
      );
      expect(
        board.pieceAt(0, 1),
        const Piece(PieceType.pawn, PieceColor.white),
      );
      expect(
        board.pieceAt(5, 6),
        const Piece(PieceType.pawn, PieceColor.black),
      );
      expect(board.pieceAt(2, 3), isNull);
    });

    test('pieceAt throws outside the board', () {
      expect(() => BoardState.initial().pieceAt(6, 0), throwsRangeError);
      expect(() => BoardState.initial().pieceAt(0, 8), throwsRangeError);
    });

    test('a capturing pawn becomes a knight; other pieces are unchanged', () {
      expect(
        BoardState.afterCapture(const Piece(PieceType.pawn, PieceColor.white)),
        const Piece(PieceType.knight, PieceColor.white),
      );
      expect(
        BoardState.afterCapture(const Piece(PieceType.rook, PieceColor.black)),
        const Piece(PieceType.rook, PieceColor.black),
      );
    });
  });
}
