// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

import 'game_state.dart';
import 'move.dart';
import 'piece.dart';
import 'square.dart';

/// Standard algebraic notation (SAN) for KnightOut.
///
/// * Castling: `O-O` (king to f-file) and `O-O-O` (king to b-file).
/// * Pawn captures always forge a Knight and are written like a promotion to
///   one: `cxd5=N`.
/// * Non-capture promotions: `b8=Q`.
/// * Suffix `+` for check, `#` for checkmate.
abstract final class Notation {
  /// SAN of the legal [move] played in [before], producing [after].
  static String san(GameState before, Move move, GameState after) {
    final suffix = after.status == GameStatus.checkmate
        ? '#'
        : after.isCheck
        ? '+'
        : '';
    if (move.isCastling) {
      return '${move.isKingsideCastle ? 'O-O' : 'O-O-O'}$suffix';
    }
    final piece = before.pieceAt(move.from)!;
    final target = Square.name(move.to);
    if (piece.kind == PieceKind.pawn) {
      if (move.isKnightForge) {
        final file = Square.fileLetters[Square.fileOf(move.from)];
        return '${file}x$target=N$suffix';
      }
      final promotion = move.promotion;
      return promotion == null
          ? '$target$suffix'
          : '$target=${promotion.sanLetter}$suffix';
    }
    final capture = move.isCapture ? 'x' : '';
    return '${piece.kind.sanLetter}${_disambiguation(before, move, piece)}'
        '$capture$target$suffix';
  }

  /// File, rank or full square needed to tell [move] apart from other legal
  /// moves of the same piece kind to the same target square.
  static String _disambiguation(GameState before, Move move, Piece piece) {
    final rivals = [
      for (final other in before.legalMoves)
        if (other.to == move.to &&
            other.from != move.from &&
            before.pieceAt(other.from) == piece)
          other.from,
    ];
    if (rivals.isEmpty) return '';
    final file = Square.fileOf(move.from);
    final rank = Square.rankOf(move.from);
    if (rivals.every((s) => Square.fileOf(s) != file)) {
      return Square.fileLetters[file];
    }
    if (rivals.every((s) => Square.rankOf(s) != rank)) return '${rank + 1}';
    return Square.name(move.from);
  }
}
