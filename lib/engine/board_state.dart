// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

/// Side to move / piece owner.
enum PieceColor { white, black }

/// Piece kinds. Knights never appear in the starting setup; a pawn becomes a
/// knight the moment it captures.
enum PieceType { pawn, knight, bishop, rook, queen, king }

/// An immutable piece on the board.
class Piece {
  const Piece(this.type, this.color);

  final PieceType type;
  final PieceColor color;

  @override
  bool operator ==(Object other) =>
      other is Piece && other.type == type && other.color == color;

  @override
  int get hashCode => Object.hash(type, color);

  @override
  String toString() => '${color.name} ${type.name}';
}

/// Placeholder immutable 6 (files) × 8 (ranks) board.
///
/// Squares are addressed by zero-based `file` (0 = a … 5 = f) and `rank`
/// (0 = White's back rank … 7 = Black's back rank).
class BoardState {
  BoardState._(this._squares);

  static const int files = 6;
  static const int ranks = 8;

  /// Back-rank order (a–f). No knights in the initial setup.
  static const List<PieceType> _backRank = [
    PieceType.rook,
    PieceType.bishop,
    PieceType.queen,
    PieceType.king,
    PieceType.bishop,
    PieceType.rook,
  ];

  final List<Piece?> _squares;

  /// Standard KnightOut starting position (knights removed).
  factory BoardState.initial() {
    final squares = List<Piece?>.filled(files * ranks, null);
    for (var file = 0; file < files; file++) {
      squares[_index(file, 0)] = Piece(_backRank[file], PieceColor.white);
      squares[_index(file, 1)] = const Piece(PieceType.pawn, PieceColor.white);
      squares[_index(file, ranks - 2)] = const Piece(
        PieceType.pawn,
        PieceColor.black,
      );
      squares[_index(file, ranks - 1)] = Piece(
        _backRank[file],
        PieceColor.black,
      );
    }
    return BoardState._(squares);
  }

  /// An empty board.
  factory BoardState.empty() =>
      BoardState._(List<Piece?>.filled(files * ranks, null));

  static int _index(int file, int rank) => rank * files + file;

  static bool isOnBoard(int file, int rank) =>
      file >= 0 && file < files && rank >= 0 && rank < ranks;

  /// The piece at [file], [rank], or null when empty.
  Piece? pieceAt(int file, int rank) {
    if (!isOnBoard(file, rank)) {
      throw RangeError('($file, $rank) is outside the $files×$ranks board');
    }
    return _squares[_index(file, rank)];
  }

  /// Number of pieces on the board.
  int get pieceCount => _squares.whereType<Piece>().length;

  /// Core KnightOut rule: the piece a mover becomes after a capture.
  /// Pawns turn into knights; every other piece is unchanged.
  static Piece afterCapture(Piece mover) => mover.type == PieceType.pawn
      ? Piece(PieceType.knight, mover.color)
      : mover;
}
