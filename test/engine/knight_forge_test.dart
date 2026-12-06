import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/engine/engine.dart';

import 'helpers.dart';

const whiteKnight = Piece(Side.white, PieceKind.knight);

void main() {
  group('Pawn → Knight on capture', () {
    test('an ordinary pawn capture forges a Knight', () {
      final before = playAll(GameState.initial(), ['c2c4', 'd7d5']);
      final result = play(before, 'c4d5');
      expect(result.transformedToKnight, isTrue);
      expect(result.move.isKnightForge, isTrue);
      expect(result.movedPiece, const Piece(Side.white, PieceKind.pawn));
      expect(result.placedPiece, whiteKnight);
      expect(result.capturedPiece, const Piece(Side.black, PieceKind.pawn));
      expect(result.state.pieceAt(sq('d5')), whiteKnight);
      expect(result.state.pieceAt(sq('c4')), isNull);
      expect(result.san, 'cxd5=N');
      expect(result.state.halfmoveClock, 0);
      expect(result.isCheck, isFalse);
    });

    test('a quiet pawn move never transforms', () {
      final result = play(GameState.initial(), 'e2e4');
      expect(result.transformedToKnight, isFalse);
      expect(result.state.pieceAt(sq('e4'))?.kind, PieceKind.pawn);
    });

    test('a back-rank capture forges a Knight with no promotion choice', () {
      final state = GameState.fromFen('r2k1r/1P4/6/6/6/6/6/3K2 w kq - 0 1');
      final toA8 = [
        for (final m in state.legalMoves)
          if (m.to == sq('a8')) m,
      ];
      expect(toA8, hasLength(1));
      expect(toA8.single.isKnightForge, isTrue);
      expect(toA8.single.promotion, isNull);
      expect(
        state.isLegal(Move(sq('b7'), sq('a8'), promotion: PieceKind.queen)),
        isFalse,
      );
      expect(
        () => state.applyMove(
          Move(sq('b7'), sq('a8'), promotion: PieceKind.queen),
        ),
        throwsArgumentError,
      );

      final result = play(state, 'b7a8');
      expect(result.transformedToKnight, isTrue);
      expect(result.state.pieceAt(sq('a8')), whiteKnight);
      expect(result.capturedPiece, const Piece(Side.black, PieceKind.rook));
      expect(result.san, 'bxa8=N');
      // Capturing the a8 rook on its home square revokes Black's O-O-O.
      expect(result.state.castlingRights, Rules.blackKingside);
      expect(result.state.toFen(), 'N2k1r/6/6/6/6/6/6/3K2 b k - 0 1');
    });

    test('a freshly forged Knight can give check', () {
      final state = GameState.fromFen('4k1/p5/3p2/2P3/6/6/6/K5 w - - 0 1');
      final result = play(state, 'c5d6');
      expect(result.transformedToKnight, isTrue);
      expect(result.isCheck, isTrue);
      expect(result.status, GameStatus.inProgress);
      expect(result.san, 'cxd6=N+');
    });

    test('a freshly forged Knight can deliver (smothered) checkmate', () {
      final state = GameState.fromFen('4rk/3bpp/2P3/6/6/6/6/K5 w - - 0 1');
      final result = play(state, 'c6d7');
      expect(result.transformedToKnight, isTrue);
      expect(result.status, GameStatus.checkmate);
      expect(result.state.winner, Side.white);
      expect(result.state.legalMoves, isEmpty);
      expect(result.san, 'cxd7=N#');
    });

    test('a forge that also discovers check is a double check', () {
      final state = GameState.fromFen('4k1/6/3b2/4P1/6/6/6/K3R1 w - - 0 1');
      final result = play(state, 'e5d6');
      expect(result.san, 'exd6=N+');
      final reply = result.state;
      expect(reply.isCheck, isTrue);
      // Only king moves answer a double check.
      expect(
        reply.legalMoves.every(
          (m) => reply.pieceAt(m.from)?.kind == PieceKind.king,
        ),
        isTrue,
      );
      expect(targetsFrom(reply, 'e8'), {'d8', 'f8', 'd7'});
    });

    test('Black pawns forge Knights too', () {
      final before = playAll(GameState.initial(), ['c2c4', 'd7d5', 'a2a3']);
      final result = play(before, 'd5c4');
      expect(result.transformedToKnight, isTrue);
      expect(
        result.state.pieceAt(sq('c4')),
        const Piece(Side.black, PieceKind.knight),
      );
      expect(result.san, 'dxc4=N');
    });
  });

  group('back-rank promotion without capture', () {
    test('offers exactly Queen, Rook, Bishop and Knight', () {
      final state = GameState.fromFen('3k2/1P4/6/6/6/6/6/3K2 w - - 0 1');
      final promotions = state.legalMovesFrom(sq('b7'));
      expect(promotions, hasLength(4));
      expect(promotions.map((m) => m.promotion).toSet(), {
        PieceKind.queen,
        PieceKind.rook,
        PieceKind.bishop,
        PieceKind.knight,
      });
      expect(promotions.every((m) => m.to == sq('b8')), isTrue);
      // A promotion needs a choice.
      expect(state.isLegal(Move(sq('b7'), sq('b8'))), isFalse);
    });

    test('places the chosen piece and writes =X', () {
      final state = GameState.fromFen('3k2/1P4/6/6/6/6/6/3K2 w - - 0 1');
      const expected = {'q': 'b8=Q+', 'r': 'b8=R+', 'b': 'b8=B', 'n': 'b8=N'};
      expected.forEach((letter, san) {
        final result = play(state, 'b7b8$letter');
        expect(result.san, san);
        expect(result.transformedToKnight, isFalse);
        expect(result.capturedPiece, isNull);
        expect(result.state.pieceAt(sq('b8'))?.kind.letter, letter);
        expect(result.state.pieceAt(sq('b8'))?.side, Side.white);
      });
    });

    test('Black promotes on rank 1', () {
      final state = GameState.fromFen('3k2/6/6/6/6/6/4p1/1K4 b - - 0 1');
      expect(state.legalMovesFrom(sq('e2')), hasLength(4));
      final queen = play(state, 'e2e1q');
      expect(
        queen.state.pieceAt(sq('e1')),
        const Piece(Side.black, PieceKind.queen),
      );
      expect(queen.san, 'e1=Q+');
      expect(play(state, 'e2e1n').san, 'e1=N');
    });
  });
}
