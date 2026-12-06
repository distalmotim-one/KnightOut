import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/engine/engine.dart';

import 'helpers.dart';

void main() {
  group('initial position', () {
    final start = GameState.initial();

    test('is the 6×8 KnightOut setup with knights removed', () {
      String rank(int r) => [
        for (var f = 0; f < Square.files; f++)
          start.pieceAt(Square.at(f, r))?.fenChar ?? '.',
      ].join();
      expect(rank(0), 'RBQKBR');
      expect(rank(1), 'PPPPPP');
      for (var r = 2; r <= 5; r++) {
        expect(rank(r), '......');
      }
      expect(rank(6), 'pppppp');
      expect(rank(7), 'rbqkbr');
      expect(start.toFen(), GameState.initialFen);
    });

    test('has 24 pieces, zero knights, White to move, all castling', () {
      final pieces = [for (var s = 0; s < Square.count; s++) ?start.pieceAt(s)];
      expect(pieces, hasLength(24));
      expect(pieces.where((p) => p.kind == PieceKind.knight), isEmpty);
      expect(start.sideToMove, Side.white);
      expect(start.castlingRights, Rules.allCastling);
      expect(start.isCheck, isFalse);
      expect(start.status, GameStatus.inProgress);
    });

    test('White has exactly 12 opening moves: every pawn, one or two', () {
      expect(start.legalMoves, hasLength(12));
      expect(start.legalMoves.map((m) => m.uci).toSet(), {
        for (final f in 'abcdef'.split('')) ...['${f}2${f}3', '${f}2${f}4'],
      });
      expect(perft(start, 1), 12);
      expect(perft(start, 2), 144);
    });

    test('a8 and f1 are light, a1 and f8 are dark', () {
      expect(Square.isDark(sq('a1')), isTrue);
      expect(Square.isDark(sq('f1')), isFalse);
      expect(Square.isDark(sq('a8')), isFalse);
      expect(Square.isDark(sq('f8')), isTrue);
    });
  });

  // Node counts cross-checked against an independent reference move
  // generator written separately (identical results on 16 positions).
  group('perft regression', () {
    const cases = {
      GameState.initialFen: 31286,
      'r2k1r/pppppp/6/6/6/6/PPPPPP/R2K1R w KQkq - 0 1': 121216,
      'r2k1r/1P4/6/6/6/6/4p1/R2K1R w KQkq - 0 1': 60257,
    };
    cases.forEach((fen, nodes) {
      test('depth 4 = $nodes for $fen', () {
        expect(perftRaw(GameState.fromFen(fen), 4), nodes);
      });
    });

    test('depth 3 on a forge-heavy middlegame', () {
      expect(
        perftRaw(
          GameState.fromFen(
            '1r3k/2p3/p1B1r1/1p1p1p/1P1b1P/1bB1p1/P1Q1PR/1RK3 w - - 3 18',
          ),
          3,
        ),
        20080,
      );
    });
  });

  group('pawns', () {
    test('push one or two squares from the start rank', () {
      expect(targetsFrom(GameState.initial(), 'c2'), {'c3', 'c4'});
      expect(targetsFrom(play(GameState.initial(), 'c2c4').state, 'd7'), {
        'd6',
        'd5',
      });
    });

    test('cannot push through or onto an occupied square', () {
      final blocked = GameState.fromFen(
        'rbqkbr/pppppp/6/6/6/2p3/PPPPPP/RBQKBR w KQkq - 0 1',
      );
      expect(targetsFrom(blocked, 'c2'), isEmpty);
      final halfBlocked = GameState.fromFen(
        'rbqkbr/pppppp/6/6/2p3/6/PPPPPP/RBQKBR w KQkq - 0 1',
      );
      expect(targetsFrom(halfBlocked, 'c2'), {'c3'});
    });

    test('there is no en passant', () {
      final before = GameState.fromFen('3k2/6/6/6/2p3/6/1P4/3K2 w - - 0 1');
      final after = play(before, 'b2b4').state;
      expect(after.toFen(), '3k2/6/6/6/1Pp3/6/6/3K2 b - - 0 1');
      expect(targetsFrom(after, 'c4'), {'c3'});
      expect(after.isLegal(Move(sq('c4'), sq('b3'))), isFalse);
    });

    test('FEN with an en-passant square is rejected', () {
      expect(
        () => GameState.fromFen('3k2/6/6/6/1Pp3/6/6/3K2 b - b3 0 1'),
        throwsFormatException,
      );
    });
  });

  group('pins and checks', () {
    test('a pawn pinned on its file may push but not capture', () {
      final state = GameState.fromFen('k5/3r2/6/6/6/4b1/3P2/3K2 w - - 0 1');
      expect(targetsFrom(state, 'd2'), {'d3', 'd4'});
    });

    test('a pawn pinned on a diagonal may only capture its pinner', () {
      final state = GameState.fromFen('k5/6/6/6/6/3b2/2P3/1K4 w - - 0 1');
      expect(targetsFrom(state, 'c2'), {'d3'});
      final result = play(state, 'c2d3');
      expect(result.transformedToKnight, isTrue);
      expect(
        result.state.pieceAt(sq('d3')),
        const Piece(Side.white, PieceKind.knight),
      );
    });

    test('a pinned bishop cannot move; a pinned rook slides on the line', () {
      final bishop = GameState.fromFen('k5/3r2/6/6/6/6/3B2/3K2 w - - 0 1');
      expect(targetsFrom(bishop, 'd2'), isEmpty);
      final rook = GameState.fromFen('k5/3r2/6/6/6/6/3R2/3K2 w - - 0 1');
      expect(targetsFrom(rook, 'd2'), {'d3', 'd4', 'd5', 'd6', 'd7'});
    });

    test('the king may not step onto an attacked square', () {
      // Rooks on the c- and e-files leave the d8 king only d7.
      final boxed = GameState.fromFen('3k2/6/6/6/6/6/6/K1R1R1 b - - 0 1');
      expect(targetsFrom(boxed, 'd8'), {'d7'});
    });

    test('a checked king cannot retreat along the checking line', () {
      final checked = GameState.fromFen('3k2/6/6/6/6/6/6/K2R2 b - - 0 1');
      expect(checked.isCheck, isTrue);
      expect(targetsFrom(checked, 'd8'), {'c8', 'e8', 'c7', 'e7'});
    });
  });
}
