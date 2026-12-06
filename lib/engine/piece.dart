// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

/// The two sides. White always moves first.
enum Side {
  white,
  black;

  /// The other side.
  Side get opponent => this == Side.white ? Side.black : Side.white;

  /// Sign of this side's packed piece codes: +1 for White, -1 for Black.
  int get sign => this == Side.white ? 1 : -1;
}

/// Kinds of pieces. [code] is the absolute value stored in the packed board.
enum PieceKind {
  pawn(1, 'p'),
  knight(2, 'n'),
  bishop(3, 'b'),
  rook(4, 'r'),
  queen(5, 'q'),
  king(6, 'k');

  const PieceKind(this.code, this.letter);

  /// Absolute packed code (1..6).
  final int code;

  /// Lower-case FEN / UCI letter.
  final String letter;

  /// Upper-case letter used in algebraic notation (e.g. `N`).
  String get sanLetter => letter.toUpperCase();

  /// The kind for an absolute packed [code] (1..6).
  static PieceKind fromCode(int code) => values[code - 1];

  /// Non-capture back-rank promotion choices, in picker order.
  static const List<PieceKind> promotionChoices = [queen, rook, bishop, knight];
}

/// An immutable piece: a [side] plus a [kind].
final class Piece {
  const Piece(this.side, this.kind);

  final Side side;
  final PieceKind kind;

  /// Signed packed code: positive for White, negative for Black.
  int get code => side.sign * kind.code;

  /// FEN character: upper-case for White, lower-case for Black.
  String get fenChar =>
      side == Side.white ? kind.letter.toUpperCase() : kind.letter;

  // Canonical instances, indexed by `code + 6`; slot 6 (code 0) is empty.
  static const List<Piece?> _byCode = [
    Piece(Side.black, PieceKind.king),
    Piece(Side.black, PieceKind.queen),
    Piece(Side.black, PieceKind.rook),
    Piece(Side.black, PieceKind.bishop),
    Piece(Side.black, PieceKind.knight),
    Piece(Side.black, PieceKind.pawn),
    null,
    Piece(Side.white, PieceKind.pawn),
    Piece(Side.white, PieceKind.knight),
    Piece(Side.white, PieceKind.bishop),
    Piece(Side.white, PieceKind.rook),
    Piece(Side.white, PieceKind.queen),
    Piece(Side.white, PieceKind.king),
  ];

  /// The piece for a signed packed [code], or null for an empty square (0).
  static Piece? fromCode(int code) => _byCode[code + 6];

  /// The piece for a FEN character, or null if [char] is not a piece letter.
  static Piece? fromFenChar(String char) {
    if (char.length != 1) return null;
    final index = 'kqrbnp_PNBRQK'.indexOf(char);
    return index < 0 || index == 6 ? null : _byCode[index];
  }

  @override
  bool operator ==(Object other) =>
      other is Piece && other.side == side && other.kind == kind;

  @override
  int get hashCode => code;

  @override
  String toString() => '${side.name} ${kind.name}';
}
