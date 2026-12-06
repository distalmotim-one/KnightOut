import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/engine/engine.dart';

import 'helpers.dart';

/// Both sides unmoved, pawn walls up, nothing between kings and rooks.
const open = 'r2k1r/pppppp/6/6/6/6/PPPPPP/R2K1R w KQkq - 0 1';

Set<String> castles(String fen) => {
  for (final m in castlingMoves(GameState.fromFen(fen)))
    m.isKingsideCastle ? 'O-O' : 'O-O-O',
};

void main() {
  group('castling (6×8)', () {
    test('both sides are offered when legal', () {
      final state = GameState.fromFen(open);
      expect(targetsFrom(state, 'd1'), {'c1', 'e1', 'b1', 'f1'});
      expect(castles(open), {'O-O', 'O-O-O'});
    });

    test('White O-O: King d1→f1, Rook f1→e1', () {
      final result = play(GameState.fromFen(open), 'd1f1');
      expect(result.isCastling, isTrue);
      expect(result.san, 'O-O');
      expect(result.rookFrom, sq('f1'));
      expect(result.rookTo, sq('e1'));
      expect(
        result.state.toFen(),
        'r2k1r/pppppp/6/6/6/6/PPPPPP/R3RK b kq - 1 1',
      );
    });

    test('White O-O-O: King d1→b1, Rook a1→c1', () {
      final result = play(GameState.fromFen(open), 'd1b1');
      expect(result.san, 'O-O-O');
      expect(result.rookFrom, sq('a1'));
      expect(result.rookTo, sq('c1'));
      expect(
        result.state.toFen(),
        'r2k1r/pppppp/6/6/6/6/PPPPPP/1KR2R b kq - 1 1',
      );
    });

    test('Black castles both ways on rank 8', () {
      final black = GameState.fromFen(open.replaceFirst(' w ', ' b '));
      expect(
        play(black, 'd8f8').state.toFen(),
        'r3rk/pppppp/6/6/6/6/PPPPPP/R2K1R w KQ - 1 2',
      );
      expect(
        play(black, 'd8b8').state.toFen(),
        '1kr2r/pppppp/6/6/6/6/PPPPPP/R2K1R w KQ - 1 2',
      );
    });

    test('rejected while in check', () {
      // Black knight e3 checks d1.
      expect(
        castles('r2k1r/pppppp/6/6/6/4n1/PPPPPP/R2K1R w KQkq - 0 1'),
        isEmpty,
      );
    });

    test('O-O rejected when the king passes through attacked e1', () {
      // Black knight f3 hits e1.
      expect(castles('r2k1r/pppppp/6/6/6/5n/PPPPPP/R2K1R w KQkq - 0 1'), {
        'O-O-O',
      });
    });

    test('O-O rejected when the destination f1 is attacked', () {
      // The open f-file lets the f8 rook hit f1.
      expect(castles('r2k1r/ppppp1/6/6/6/6/PPPPP1/R2K1R w KQkq - 0 1'), {
        'O-O-O',
      });
    });

    test('O-O-O rejected when c1 or b1 is attacked', () {
      // Black knight b3 hits c1; black knight a3 hits b1.
      expect(castles('r2k1r/pppppp/6/6/6/1n4/PPPPPP/R2K1R w KQkq - 0 1'), {
        'O-O',
      });
      expect(castles('r2k1r/pppppp/6/6/6/n5/PPPPPP/R2K1R w KQkq - 0 1'), {
        'O-O',
      });
    });

    test('rejected when a piece stands in between', () {
      expect(castles('r2k1r/pppppp/6/6/6/6/PPPPPP/RB1K1R w KQkq - 0 1'), {
        'O-O',
      });
      expect(castles('r2k1r/pppppp/6/6/6/6/PPPPPP/R1QK1R w KQkq - 0 1'), {
        'O-O',
      });
      expect(castles('r2k1r/pppppp/6/6/6/6/PPPPPP/R2KBR w KQkq - 0 1'), {
        'O-O-O',
      });
      expect(castlingMoves(GameState.initial()), isEmpty);
    });

    test('a rook that moved and came back has lost its right', () {
      final state = playAll(GameState.fromFen(open), [
        'f1e1',
        'f8e8',
        'e1f1',
        'e8f8',
      ]);
      expect(FenData.formatCastling(state.castlingRights), 'Qq');
      expect(castles(state.toFen()), {'O-O-O'});
    });

    test('a king that moved and came back has lost both rights', () {
      final state = playAll(GameState.fromFen(open), [
        'd1e1',
        'd8e8',
        'e1d1',
        'e8d8',
      ]);
      expect(state.castlingRights, 0);
      expect(castlingMoves(state), isEmpty);
    });

    test('a rook captured on its home square revokes that right', () {
      final state = GameState.fromFen(
        'r2k1r/ppppp1/6/6/6/6/PPPPP1/R2K1R b KQkq - 0 1',
      );
      final result = play(state, 'f8f1');
      // It is even a back-rank mate: c1 is x-rayed through the king.
      expect(result.san, 'Rxf1#');
      expect(result.status, GameStatus.checkmate);
      // White lost K (rook captured on f1); Black lost k (rook left f8).
      expect(FenData.formatCastling(result.state.castlingRights), 'Qq');
    });

    test('FEN rights without their king and rook are dropped', () {
      final state = GameState.fromFen(
        'r2k2/pppppp/6/6/6/6/PPPPPP/R2K1R w KQkq - 0 1',
      );
      expect(FenData.formatCastling(state.castlingRights), 'KQq');
    });
  });
}
