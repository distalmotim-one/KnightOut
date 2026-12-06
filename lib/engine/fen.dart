// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

import 'dart:typed_data';

import 'piece.dart';
import 'rules.dart';
import 'square.dart';

/// Raw contents of a 6×8 KnightOut FEN string.
///
/// Format: `<placement> <side> <castling> - [<halfmove> [<fullmove>]]`, e.g.
/// the start position `rbqkbr/pppppp/6/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1`.
/// Placement lists ranks 8→1, six files each. The en-passant field is kept
/// for FEN familiarity but must always be `-`: KnightOut has no en passant.
final class FenData {
  const FenData({
    required this.board,
    required this.sideToMove,
    required this.castlingRights,
    required this.halfmoveClock,
    required this.fullmoveNumber,
  });

  final Int8List board;
  final Side sideToMove;
  final int castlingRights;
  final int halfmoveClock;
  final int fullmoveNumber;

  /// Parses and validates [fen]. Throws [FormatException] when invalid.
  ///
  /// Castling rights not backed by an unmoved king and rook on their home
  /// squares are dropped.
  factory FenData.parse(String fen) {
    final fields = fen.trim().split(RegExp(r'\s+'));
    if (fields.length < 4 || fields.length > 6) {
      throw FormatException('Expected 4 to 6 FEN fields', fen);
    }
    final board = _parsePlacement(fields[0], fen);
    final side = switch (fields[1]) {
      'w' => Side.white,
      'b' => Side.black,
      _ => throw FormatException('Side to move must be "w" or "b"', fen),
    };
    final castling = _parseCastling(fields[2], fen) & _backedRights(board);
    if (fields[3] != '-') {
      throw FormatException('KnightOut has no en passant: use "-"', fen);
    }
    final halfmove = fields.length > 4 ? int.tryParse(fields[4]) : 0;
    final fullmove = fields.length > 5 ? int.tryParse(fields[5]) : 1;
    if (halfmove == null || halfmove < 0) {
      throw FormatException('Invalid halfmove clock', fen);
    }
    if (fullmove == null || fullmove < 1) {
      throw FormatException('Invalid fullmove number', fen);
    }
    return FenData(
      board: board,
      sideToMove: side,
      castlingRights: castling,
      halfmoveClock: halfmove,
      fullmoveNumber: fullmove,
    );
  }

  /// Serializes to canonical FEN.
  String format() {
    final buffer = StringBuffer();
    for (var rank = Square.ranks - 1; rank >= 0; rank--) {
      var empty = 0;
      for (var file = 0; file < Square.files; file++) {
        final piece = Piece.fromCode(board[Square.at(file, rank)]);
        if (piece == null) {
          empty++;
          continue;
        }
        if (empty > 0) buffer.write(empty);
        empty = 0;
        buffer.write(piece.fenChar);
      }
      if (empty > 0) buffer.write(empty);
      if (rank > 0) buffer.write('/');
    }
    buffer
      ..write(sideToMove == Side.white ? ' w ' : ' b ')
      ..write(formatCastling(castlingRights))
      ..write(' - ')
      ..write(halfmoveClock)
      ..write(' ')
      ..write(fullmoveNumber);
    return buffer.toString();
  }

  /// `KQkq`-style castling field, or `-`.
  static String formatCastling(int rights) {
    if (rights == 0) return '-';
    return [
      if (rights & Rules.whiteKingside != 0) 'K',
      if (rights & Rules.whiteQueenside != 0) 'Q',
      if (rights & Rules.blackKingside != 0) 'k',
      if (rights & Rules.blackQueenside != 0) 'q',
    ].join();
  }

  static Int8List _parsePlacement(String placement, String fen) {
    final rows = placement.split('/');
    if (rows.length != Square.ranks) {
      throw FormatException('Placement needs ${Square.ranks} ranks', fen);
    }
    final board = Int8List(Square.count);
    for (var i = 0; i < Square.ranks; i++) {
      final rank = Square.ranks - 1 - i;
      var file = 0;
      for (final char in rows[i].split('')) {
        final skip = int.tryParse(char);
        if (skip != null) {
          if (skip < 1) throw FormatException('Invalid empty count', fen);
          file += skip;
          if (file > Square.files) {
            throw FormatException('Rank ${rank + 1} is too long', fen);
          }
          continue;
        }
        final piece = Piece.fromFenChar(char);
        if (piece == null) {
          throw FormatException('Invalid piece character "$char"', fen);
        }
        if (file >= Square.files) {
          throw FormatException('Rank ${rank + 1} is too long', fen);
        }
        if (piece.kind == PieceKind.pawn &&
            (rank == 0 || rank == Square.ranks - 1)) {
          throw FormatException('Pawns cannot stand on rank ${rank + 1}', fen);
        }
        board[Square.at(file, rank)] = piece.code;
        file++;
      }
      if (file != Square.files) {
        throw FormatException(
          'Rank ${rank + 1} must have ${Square.files} files',
          fen,
        );
      }
    }
    for (final side in Side.values) {
      final king = side.sign * PieceKind.king.code;
      if (board.where((code) => code == king).length != 1) {
        throw FormatException('Each side needs exactly one king', fen);
      }
    }
    return board;
  }

  static int _parseCastling(String field, String fen) {
    if (field == '-') return 0;
    var rights = 0;
    for (final char in field.split('')) {
      final bit = switch (char) {
        'K' => Rules.whiteKingside,
        'Q' => Rules.whiteQueenside,
        'k' => Rules.blackKingside,
        'q' => Rules.blackQueenside,
        _ => throw FormatException('Invalid castling field', fen),
      };
      if (rights & bit != 0) {
        throw FormatException('Duplicate castling right', fen);
      }
      rights |= bit;
    }
    return rights;
  }

  /// Rights still possible given where kings and rooks stand.
  static int _backedRights(Int8List board) {
    var rights = 0;
    for (final side in Side.values) {
      final rank = Rules.homeRank(side);
      if (board[Square.at(3, rank)] != side.sign * PieceKind.king.code) {
        continue;
      }
      final rook = side.sign * PieceKind.rook.code;
      if (board[Square.at(5, rank)] == rook) {
        rights |= side == Side.white
            ? Rules.whiteKingside
            : Rules.blackKingside;
      }
      if (board[Square.at(0, rank)] == rook) {
        rights |= side == Side.white
            ? Rules.whiteQueenside
            : Rules.blackQueenside;
      }
    }
    return rights;
  }
}
