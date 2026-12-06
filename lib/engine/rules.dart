// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

import 'dart:typed_data';

import 'move.dart';
import 'piece.dart';
import 'square.dart';

/// Low-level KnightOut rules on a packed board.
///
/// A board is an `Int8List(48)` of signed piece codes (see [Piece.code]):
/// `0` empty, `+1..+6` White pawn..king, `-1..-6` Black. These functions are
/// allocation-light so a future alpha-beta search can reuse them directly.
abstract final class Rules {
  static const int _pawn = 1, _knight = 2, _bishop = 3, _rook = 4;
  static const int _queen = 5, _king = 6;

  // Castling-rights bits (FEN order K, Q, k, q).
  static const int whiteKingside = 1;
  static const int whiteQueenside = 2;
  static const int blackKingside = 4;
  static const int blackQueenside = 8;
  static const int allCastling = 15;

  /// Rights cleared when a piece moves from or to each square: the kings'
  /// and rooks' home squares (moving, or being captured, revokes the right).
  static final Int8List _castlingMask = () {
    final mask = Int8List(Square.count);
    mask[Square.d1] = whiteKingside | whiteQueenside;
    mask[Square.a1] = whiteQueenside;
    mask[Square.f1] = whiteKingside;
    mask[Square.d8] = blackKingside | blackQueenside;
    mask[Square.a8] = blackQueenside;
    mask[Square.f8] = blackKingside;
    return mask;
  }();

  // Direction vectors (file, rank): 0-3 orthogonal, 4-7 diagonal.
  static const List<(int, int)> _directions = [
    (0, 1), (0, -1), (1, 0), (-1, 0), //
    (1, 1), (-1, 1), (1, -1), (-1, -1),
  ];

  /// `_rays[direction][square]`: squares in that direction, nearest first.
  static final List<List<Int8List>> _rays = [
    for (final (df, dr) in _directions)
      [
        for (var sq = 0; sq < Square.count; sq++)
          Int8List.fromList([
            for (
              var f = Square.fileOf(sq) + df, r = Square.rankOf(sq) + dr;
              Square.isOnBoard(f, r);
              f += df, r += dr
            )
              Square.at(f, r),
          ]),
      ],
  ];

  static final List<Int8List> _knightTargets = _leaperTable(const [
    (1, 2), (2, 1), (2, -1), (1, -2), //
    (-1, -2), (-2, -1), (-2, 1), (-1, 2),
  ]);

  static final List<Int8List> _kingTargets = _leaperTable(const [
    (0, 1), (1, 1), (1, 0), (1, -1), //
    (0, -1), (-1, -1), (-1, 0), (-1, 1),
  ]);

  static List<Int8List> _leaperTable(List<(int, int)> deltas) => [
    for (var sq = 0; sq < Square.count; sq++)
      Int8List.fromList([
        for (final (df, dr) in deltas)
          if (Square.isOnBoard(Square.fileOf(sq) + df, Square.rankOf(sq) + dr))
            Square.at(Square.fileOf(sq) + df, Square.rankOf(sq) + dr),
      ]),
  ];

  /// Castling rights remaining after [move] is played.
  static int castlingAfter(int rights, Move move) =>
      rights & ~(_castlingMask[move.from] | _castlingMask[move.to]);

  /// Home rank (0-based) of [side]'s pieces.
  static int homeRank(Side side) => side == Side.white ? 0 : Square.ranks - 1;

  /// Rook squares (from, to) for a castling move by [side].
  static (int, int) castlingRookSquares(Side side, {required bool kingside}) {
    final rank = homeRank(side);
    return kingside
        ? (Square.at(5, rank), Square.at(4, rank)) // f→e
        : (Square.at(0, rank), Square.at(2, rank)); // a→c
  }

  /// Square of [side]'s king, or -1 if absent.
  static int findKing(Int8List board, Side side) {
    final king = side.sign * _king;
    for (var sq = 0; sq < Square.count; sq++) {
      if (board[sq] == king) return sq;
    }
    return -1;
  }

  /// Whether [square] is attacked by any piece of side [by].
  static bool isAttacked(Int8List board, int square, Side by) {
    final s = by.sign;
    final file = Square.fileOf(square);
    // A pawn of [by] attacking [square] stands one rank behind it.
    final pawnRank = Square.rankOf(square) - s;
    if (pawnRank >= 0 && pawnRank < Square.ranks) {
      if (file > 0 && board[Square.at(file - 1, pawnRank)] == s * _pawn) {
        return true;
      }
      if (file < Square.files - 1 &&
          board[Square.at(file + 1, pawnRank)] == s * _pawn) {
        return true;
      }
    }
    for (final t in _knightTargets[square]) {
      if (board[t] == s * _knight) return true;
    }
    for (final t in _kingTargets[square]) {
      if (board[t] == s * _king) return true;
    }
    for (var dir = 0; dir < 8; dir++) {
      final slider = dir < 4 ? s * _rook : s * _bishop;
      for (final t in _rays[dir][square]) {
        final code = board[t];
        if (code == 0) continue;
        if (code == slider || code == s * _queen) return true;
        break;
      }
    }
    return false;
  }

  /// Whether [side]'s king is currently attacked.
  static bool isInCheck(Int8List board, Side side) {
    final king = findKing(board, side);
    return king >= 0 && isAttacked(board, king, side.opponent);
  }

  /// Appends all pseudo-legal moves for [side] to [out] (castling included,
  /// with its not-in-check / safe-path conditions already applied).
  static void generatePseudoLegal(
    Int8List board,
    Side side,
    int castlingRights,
    List<Move> out,
  ) {
    final s = side.sign;
    for (var sq = 0; sq < Square.count; sq++) {
      final code = board[sq] * s; // > 0 for our pieces
      if (code <= 0) continue;
      switch (code) {
        case _pawn:
          _pawnMoves(board, sq, side, out);
        case _knight:
          _leaperMoves(board, sq, s, _knightTargets[sq], out);
        case _bishop:
          _sliderMoves(board, sq, s, 4, 8, out);
        case _rook:
          _sliderMoves(board, sq, s, 0, 4, out);
        case _queen:
          _sliderMoves(board, sq, s, 0, 8, out);
        case _king:
          _leaperMoves(board, sq, s, _kingTargets[sq], out);
      }
    }
    _castlingMoves(board, side, castlingRights, out);
  }

  /// All legal moves for [side]: pseudo-legal moves that do not leave the
  /// mover's own king in check (pins, double checks and discovered checks
  /// are all handled by this filter).
  static List<Move> generateLegal(
    Int8List board,
    Side side,
    int castlingRights,
  ) {
    final pseudo = <Move>[];
    generatePseudoLegal(board, side, castlingRights, pseudo);
    final king = findKing(board, side);
    final scratch = Int8List(Square.count);
    final legal = <Move>[];
    for (final move in pseudo) {
      scratch.setAll(0, board);
      playOnBoard(scratch, move, side);
      final kingSquare = board[move.from] == side.sign * _king ? move.to : king;
      if (!isAttacked(scratch, kingSquare, side.opponent)) legal.add(move);
    }
    return legal;
  }

  /// Plays an already-legal [move] by [side] on [board], in place.
  static void playOnBoard(Int8List board, Move move, Side side) {
    final moving = board[move.from];
    if (move.isCastling) {
      final (rookFrom, rookTo) = castlingRookSquares(
        side,
        kingside: move.isKingsideCastle,
      );
      final rook = board[rookFrom];
      board[move.from] = 0;
      board[rookFrom] = 0;
      board[rookTo] = rook;
      board[move.to] = moving;
      return;
    }
    board[move.from] = 0;
    board[move.to] = placedCode(moving, move, side);
  }

  /// The code that lands on [Move.to]: a Knight after a pawn capture, the
  /// chosen piece after a promotion, otherwise the moving piece itself.
  static int placedCode(int moving, Move move, Side side) {
    if (move.isKnightForge) return side.sign * _knight;
    final promotion = move.promotion;
    if (promotion != null) return side.sign * promotion.code;
    return moving;
  }

  /// FIDE-style dead positions: K v K, a single minor piece, or only
  /// bishops that all stand on one colour. Any pawn keeps the game alive.
  static bool hasInsufficientMaterial(Int8List board) {
    var knights = 0, darkBishops = 0, lightBishops = 0;
    for (var sq = 0; sq < Square.count; sq++) {
      switch (board[sq].abs()) {
        case _pawn || _rook || _queen:
          return false;
        case _knight:
          knights++;
        case _bishop:
          if (Square.isDark(sq)) {
            darkBishops++;
          } else {
            lightBishops++;
          }
      }
    }
    if (knights + darkBishops + lightBishops <= 1) return true;
    return knights == 0 && (darkBishops == 0 || lightBishops == 0);
  }

  static void _pawnMoves(Int8List board, int sq, Side side, List<Move> out) {
    final s = side.sign;
    final file = Square.fileOf(sq);
    final rank = Square.rankOf(sq);
    final nextRank = rank + s;
    if (nextRank < 0 || nextRank >= Square.ranks) return;
    final lastRank = homeRank(side.opponent);
    final one = Square.at(file, nextRank);
    if (board[one] == 0) {
      if (nextRank == lastRank) {
        for (final kind in PieceKind.promotionChoices) {
          out.add(Move(sq, one, promotion: kind));
        }
      } else {
        out.add(Move(sq, one));
        final startRank = side == Side.white ? 1 : Square.ranks - 2;
        if (rank == startRank) {
          final two = Square.at(file, nextRank + s);
          if (board[two] == 0) {
            out.add(Move(sq, two, flags: Move.doublePushFlag));
          }
        }
      }
    }
    // Captures (always forge a Knight — even onto the back rank). No en
    // passant exists in KnightOut.
    for (final df in const [-1, 1]) {
      final f = file + df;
      if (f < 0 || f >= Square.files) continue;
      final target = Square.at(f, nextRank);
      if (board[target] * s < 0) {
        out.add(
          Move(sq, target, flags: Move.captureFlag | Move.knightForgeFlag),
        );
      }
    }
  }

  static void _leaperMoves(
    Int8List board,
    int sq,
    int s,
    Int8List targets,
    List<Move> out,
  ) {
    for (final t in targets) {
      final code = board[t] * s;
      if (code == 0) {
        out.add(Move(sq, t));
      } else if (code < 0) {
        out.add(Move(sq, t, flags: Move.captureFlag));
      }
    }
  }

  static void _sliderMoves(
    Int8List board,
    int sq,
    int s,
    int firstDir,
    int endDir,
    List<Move> out,
  ) {
    for (var dir = firstDir; dir < endDir; dir++) {
      for (final t in _rays[dir][sq]) {
        final code = board[t] * s;
        if (code == 0) {
          out.add(Move(sq, t));
          continue;
        }
        if (code < 0) out.add(Move(sq, t, flags: Move.captureFlag));
        break;
      }
    }
  }

  /// 6×8 castling. King starts on d1/d8.
  /// * O-O:   K d→f, R f→e. Needs e empty; d, e, f not attacked.
  /// * O-O-O: K d→b, R a→c. Needs b, c empty; d, c, b not attacked.
  static void _castlingMoves(
    Int8List board,
    Side side,
    int rights,
    List<Move> out,
  ) {
    final kingsideRight = side == Side.white ? whiteKingside : blackKingside;
    final queensideRight = side == Side.white ? whiteQueenside : blackQueenside;
    if (rights & (kingsideRight | queensideRight) == 0) return;
    final rank = homeRank(side);
    final kingSquare = Square.at(3, rank);
    if (board[kingSquare] != side.sign * _king) return;
    final enemy = side.opponent;
    if (isAttacked(board, kingSquare, enemy)) return;
    final rook = side.sign * _rook;
    bool safe(int file) => !isAttacked(board, Square.at(file, rank), enemy);
    bool empty(int file) => board[Square.at(file, rank)] == 0;

    if (rights & kingsideRight != 0 &&
        board[Square.at(5, rank)] == rook &&
        empty(4) &&
        safe(4) &&
        safe(5)) {
      out.add(
        Move(kingSquare, Square.at(5, rank), flags: Move.castleKingsideFlag),
      );
    }
    if (rights & queensideRight != 0 &&
        board[Square.at(0, rank)] == rook &&
        empty(1) &&
        empty(2) &&
        safe(2) &&
        safe(1)) {
      out.add(
        Move(kingSquare, Square.at(1, rank), flags: Move.castleQueensideFlag),
      );
    }
  }
}
