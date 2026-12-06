import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/engine/engine.dart';

import 'helpers.dart';

GameStatus statusOf(String fen) => GameState.fromFen(fen).status;

void main() {
  group('checkmate and stalemate', () {
    test('back-rank mate', () {
      final state = GameState.fromFen('3k2/2ppp1/6/6/6/6/6/R2K2 w - - 0 1');
      final result = play(state, 'a1a8');
      expect(result.san, 'Ra8#');
      expect(result.status, GameStatus.checkmate);
      expect(result.state.winner, Side.white);
      expect(result.state.isGameOver, isTrue);
      expect(result.state.legalMoves, isEmpty);
    });

    test('stalemate: no legal moves and not in check', () {
      final state = GameState.fromFen('k5/6/6/2Q3/6/6/6/5K w - - 0 1');
      final result = play(state, 'c5c7');
      expect(result.san, 'Qc7');
      expect(result.status, GameStatus.stalemate);
      expect(result.status.isDraw, isTrue);
      expect(result.state.winner, isNull);
    });

    test('no move may be played once the game is over', () {
      final mated = play(
        GameState.fromFen('3k2/2ppp1/6/6/6/6/6/R2K2 w - - 0 1'),
        'a1a8',
      ).state;
      expect(() => play(mated, 'd8e8'), throwsStateError);
      final drawn = GameState.fromFen('3k2/6/6/6/6/6/6/3K2 w - - 0 1');
      expect(drawn.legalMoves, isNotEmpty);
      expect(() => play(drawn, 'd1e1'), throwsStateError);
    });
  });

  group('insufficient material', () {
    test('dead positions are drawn', () {
      for (final fen in [
        '3k2/6/6/6/6/6/6/3K2 w - - 0 1', // K v K
        '3k2/6/6/6/6/6/6/2BK2 w - - 0 1', // K+B v K
        '3k2/6/6/6/6/6/6/2NK2 w - - 0 1', // K+N v K
        '1b1k2/6/6/6/6/6/6/2BK2 w - - 0 1', // same-coloured bishops
      ]) {
        expect(
          statusOf(fen),
          GameStatus.drawByInsufficientMaterial,
          reason: fen,
        );
      }
    });

    test('positions with mating material play on', () {
      for (final fen in [
        '2bk2/6/6/6/6/6/6/2BK2 w - - 0 1', // opposite-coloured bishops
        '3k2/6/6/6/6/6/6/1NNK2 w - - 0 1', // two knights
        '3k2/6/6/6/6/6/6/R2K2 w - - 0 1', // rook
        '3k2/6/6/6/6/6/1P4/3K2 w - - 0 1', // pawn (it can still forge)
      ]) {
        expect(statusOf(fen), GameStatus.inProgress, reason: fen);
      }
    });

    test('a capture that leaves bare kings draws immediately', () {
      final state = GameState.fromFen('3k2/6/6/6/6/6/2p3/3K2 w - - 0 1');
      final result = play(state, 'd1c2');
      expect(result.san, 'Kxc2');
      expect(result.status, GameStatus.drawByInsufficientMaterial);
    });
  });

  group('fifty-move rule', () {
    test('the 100th reversible ply draws', () {
      final state = GameState.fromFen('3k2/6/6/6/6/6/6/R2K2 w - - 99 60');
      expect(state.status, GameStatus.inProgress);
      final result = play(state, 'a1a2');
      expect(result.state.halfmoveClock, 100);
      expect(result.status, GameStatus.drawByFiftyMoveRule);
    });

    test('pawn moves and captures reset the clock', () {
      final state = GameState.fromFen('3k2/6/6/6/6/6/1P4/R2K2 w - - 99 60');
      final result = play(state, 'b2b3');
      expect(result.state.halfmoveClock, 0);
      expect(result.status, GameStatus.inProgress);
    });

    test('checkmate on the 100th ply is still checkmate', () {
      final state = GameState.fromFen('3k2/2ppp1/6/6/6/6/6/R2K2 w - - 99 60');
      expect(play(state, 'a1a8').status, GameStatus.checkmate);
    });
  });

  group('threefold repetition', () {
    const shuffle = ['a1a2', 'a8a7', 'a2a1', 'a7a8'];

    test('the third occurrence of a position draws', () {
      var state = GameState.fromFen('r2k2/6/6/6/6/6/6/R2K2 w - - 0 1');
      expect(state.repetitionCount, 1);
      state = playAll(state, shuffle);
      expect(state.repetitionCount, 2);
      expect(state.status, GameStatus.inProgress);
      state = playAll(state, shuffle.take(3));
      expect(state.status, GameStatus.inProgress);
      state = play(state, shuffle.last).state;
      expect(state.repetitionCount, 3);
      expect(state.status, GameStatus.drawByThreefoldRepetition);
    });

    test('lost castling rights make an otherwise equal position new', () {
      const rookShuffle = ['f1f2', 'f8f7', 'f2f1', 'f7f8'];
      final start = GameState.fromFen('r2k1r/6/6/6/6/6/6/R2K1R w KQkq - 0 1');
      var state = playAll(start, rookShuffle);
      // Same squares and side to move as the start, but rights are now Qq.
      expect(state.toFen().split(' ').first, start.toFen().split(' ').first);
      expect(FenData.formatCastling(state.castlingRights), 'Qq');
      expect(state.hash, isNot(start.hash));
      expect(state.repetitionCount, 1);
      state = playAll(state, rookShuffle);
      expect(state.repetitionCount, 2);
      expect(state.status, GameStatus.inProgress);
    });
  });
}
