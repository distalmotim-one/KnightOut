import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/engine/engine.dart';

import 'helpers.dart';

void main() {
  group('FEN', () {
    test('round-trips canonical positions', () {
      for (final fen in [
        GameState.initialFen,
        'r2k1r/pppppp/6/6/6/6/PPPPPP/R2K1R w KQkq - 0 1',
        'r2k1r/pppppp/6/6/6/6/PPPPPP/R2K1R b Kq - 3 17',
        'N2k1r/6/6/6/6/6/6/3K2 b k - 0 1',
        '4rk/3bpp/2P3/6/6/6/6/K5 w - - 0 1',
        '3k2/6/6/6/1Pp3/6/6/3K2 b - - 0 1',
      ]) {
        expect(GameState.fromFen(fen).toFen(), fen);
      }
    });

    test('missing clocks default to 0 and 1', () {
      expect(
        GameState.fromFen('3k2/6/6/6/6/6/6/3K2 w - -').toFen(),
        '3k2/6/6/6/6/6/6/3K2 w - - 0 1',
      );
    });

    test('rejects malformed or illegal positions', () {
      for (final fen in [
        '',
        'rbqkbr/pppppp/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1', // 7 ranks
        'rbqkbr/ppppppp/6/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1', // 7 files
        'rbqkbr/pppppp/7/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1',
        'rbqkbr/ppppp/6/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1', // 5 files
        'rbqkbr/ppxppp/6/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1', // bad piece
        'rbqqbr/pppppp/6/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1', // no black king
        'rbkkbr/pppppp/6/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1', // two kings
        'rbqkbP/pppppp/6/6/6/6/1PPPPP/RBQKBR w KQkq - 0 1', // pawn on rank 8
        GameState.initialFen.replaceFirst(' w ', ' x '),
        GameState.initialFen.replaceFirst('KQkq', 'KXkq'),
        GameState.initialFen.replaceFirst('KQkq', 'KKkq'),
        GameState.initialFen.replaceFirst(' - 0 1', ' c3 0 1'),
        GameState.initialFen.replaceFirst(' 0 1', ' -1 1'),
        GameState.initialFen.replaceFirst(' 0 1', ' 0 0'),
        '3k2/6/6/6/6/6/6/3RK1 w - - 0 1', // side not to move is in check
      ]) {
        expect(
          () => GameState.fromFen(fen),
          throwsFormatException,
          reason: fen,
        );
      }
    });
  });

  group('moves', () {
    test('UCI text round-trips', () {
      for (final uci in ['c2c4', 'b7b8q', 'e2e1n', 'd1f1']) {
        expect(Move.parse(uci).uci, uci);
      }
      expect(() => Move.parse('c2c9'), throwsFormatException);
      expect(() => Move.parse('g2g4'), throwsFormatException);
      expect(() => Move.parse('b7b8k'), throwsFormatException);
    });

    test('illegal moves are rejected', () {
      expect(() => play(GameState.initial(), 'c2c5'), throwsArgumentError);
      expect(() => play(GameState.initial(), 'a1a3'), throwsArgumentError);
      expect(() => play(GameState.initial(), 'c7c5'), throwsArgumentError);
    });

    test('SAN disambiguates pieces of the same kind', () {
      // Knights on b3 and f3 can both reach d4 (and d2).
      final byFile = GameState.fromFen('3k2/6/6/6/6/1N3N/6/3K2 w - - 0 1');
      expect(play(byFile, 'b3d4').san, 'Nbd4');
      // Rooks on a1 and a5 can both reach a3.
      final byRank = GameState.fromFen('3k2/6/6/R5/6/6/6/R2K2 w - - 0 1');
      expect(play(byRank, 'a5a3').san, 'R5a3');
    });
  });

  group('history', () {
    test('undo restores every earlier snapshot exactly', () {
      const moves = ['c2c4', 'd7d5', 'c4d5', 'e7e5', 'd5c7'];
      final fens = <String>[];
      var state = GameState.initial();
      for (final uci in moves) {
        fens.add(state.toFen());
        state = play(state, uci).state;
      }
      expect(state.moveHistory.map((m) => m.uci), moves);
      for (final fen in fens.reversed) {
        final before = state;
        state = state.undo();
        expect(state.toFen(), fen);
        expect(state.hash, GameState.fromFen(fen).hash);
        expect(before.previous, same(state));
      }
      expect(state.canUndo, isFalse);
      expect(state.undo, throwsStateError);
    });

    test('random games keep every invariant (hash, FEN, kings, pawns)', () {
      final random = Random(20261206);
      for (var game = 0; game < 24; game++) {
        var state = GameState.initial();
        for (var ply = 0; ply < 160 && !state.isGameOver; ply++) {
          final moves = state.legalMoves;
          final move = moves[random.nextInt(moves.length)];
          final mover = state.sideToMove;
          final result = state.applyMove(move);
          state = result.state;

          expect(Rules.isInCheck(state.board, mover), isFalse);
          final rebuilt = GameState.fromFen(state.toFen());
          expect(rebuilt.hash, state.hash, reason: state.toFen());
          expect(rebuilt.legalMoves.toSet(), state.legalMoves.toSet());
          if (result.transformedToKnight) {
            expect(result.placedPiece.kind, PieceKind.knight);
            expect(result.capturedPiece, isNotNull);
          }
          expect(state.undo().toFen(), isNot(state.toFen()));
        }
        if (state.legalMoves.isEmpty) {
          expect(
            state.status,
            anyOf(GameStatus.checkmate, GameStatus.stalemate),
          );
        }
      }
    });
  });
}
