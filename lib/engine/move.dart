// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

import 'piece.dart';
import 'square.dart';

/// A move from [from] to [to].
///
/// Moves produced by the move generator carry [flags] describing what the
/// move does. Equality only compares [from], [to] and [promotion], so a bare
/// `Move(from, to)` built from user input matches the generated legal move.
///
/// Castling is encoded as the king's move: White O-O is `d1→f1`, O-O-O is
/// `d1→b1` (Black: `d8→f8` / `d8→b8`).
final class Move {
  const Move(this.from, this.to, {this.promotion, this.flags = 0});

  /// Parses UCI-style text such as `c2c4` or `b7b8q`.
  factory Move.parse(String uci) {
    if (uci.length != 4 && uci.length != 5) {
      throw FormatException('Invalid move', uci);
    }
    final from = Square.parse(uci.substring(0, 2));
    final to = Square.parse(uci.substring(2, 4));
    PieceKind? promotion;
    if (uci.length == 5) {
      promotion = switch (uci[4]) {
        'q' => PieceKind.queen,
        'r' => PieceKind.rook,
        'b' => PieceKind.bishop,
        'n' => PieceKind.knight,
        _ => throw FormatException('Invalid promotion piece', uci),
      };
    }
    return Move(from, to, promotion: promotion);
  }

  final int from;
  final int to;

  /// Piece chosen for a non-capture back-rank promotion.
  final PieceKind? promotion;

  final int flags;

  static const int captureFlag = 1;
  static const int doublePushFlag = 2;
  static const int castleKingsideFlag = 4;
  static const int castleQueensideFlag = 8;

  /// Set on pawn captures: the pawn becomes a Knight on [to].
  static const int knightForgeFlag = 16;

  bool get isCapture => flags & captureFlag != 0;
  bool get isDoublePush => flags & doublePushFlag != 0;
  bool get isKingsideCastle => flags & castleKingsideFlag != 0;
  bool get isQueensideCastle => flags & castleQueensideFlag != 0;
  bool get isCastling => isKingsideCastle || isQueensideCastle;

  /// A pawn capture: the pawn transforms into a Knight.
  bool get isKnightForge => flags & knightForgeFlag != 0;

  bool get isPromotion => promotion != null;

  /// UCI-style text, e.g. `c2c4`, `b7b8q`.
  String get uci =>
      '${Square.name(from)}${Square.name(to)}${promotion?.letter ?? ''}';

  @override
  bool operator ==(Object other) =>
      other is Move &&
      other.from == from &&
      other.to == to &&
      other.promotion == promotion;

  @override
  int get hashCode => Object.hash(from, to, promotion);

  @override
  String toString() => 'Move($uci)';
}
