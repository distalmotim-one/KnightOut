// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

import 'dart:typed_data';

import 'fen.dart';
import 'move.dart';
import 'notation.dart';
import 'piece.dart';
import 'rules.dart';
import 'zobrist.dart';

/// Result of a position.
enum GameStatus {
  inProgress,
  checkmate,
  stalemate,
  drawByInsufficientMaterial,
  drawByFiftyMoveRule,
  drawByThreefoldRepetition;

  bool get isGameOver => this != GameStatus.inProgress;

  bool get isDraw => isGameOver && this != GameStatus.checkmate;
}

/// An immutable KnightOut position snapshot plus the history that led to it.
///
/// [applyMove] never mutates; it returns a [MoveResult] whose `state` links
/// back through [previous], which gives full [undo] and the position history
/// used for threefold-repetition detection.
final class GameState {
  GameState._(
    this._board, {
    required this.sideToMove,
    required this.castlingRights,
    required this.halfmoveClock,
    required this.fullmoveNumber,
    required this.hash,
    this.previous,
    this.lastMove,
  });

  /// The KnightOut start position: knights removed, White to move.
  static const String initialFen =
      'rbqkbr/pppppp/6/6/6/6/PPPPPP/RBQKBR w KQkq - 0 1';

  factory GameState.initial() => GameState.fromFen(initialFen);

  /// Parses a 6×8 FEN (see [FenData]). Throws [FormatException] if invalid,
  /// including positions where the side not to move is in check.
  factory GameState.fromFen(String fen) {
    final data = FenData.parse(fen);
    if (Rules.isInCheck(data.board, data.sideToMove.opponent)) {
      throw FormatException('The side not to move is in check', fen);
    }
    return GameState._(
      data.board,
      sideToMove: data.sideToMove,
      castlingRights: data.castlingRights,
      halfmoveClock: data.halfmoveClock,
      fullmoveNumber: data.fullmoveNumber,
      hash: Zobrist.hashOf(data.board, data.sideToMove, data.castlingRights),
    );
  }

  final Int8List _board;
  final Side sideToMove;

  /// Bitmask of [Rules.whiteKingside], [Rules.whiteQueenside],
  /// [Rules.blackKingside] and [Rules.blackQueenside].
  final int castlingRights;

  /// Plies since the last capture or pawn move (fifty-move rule).
  final int halfmoveClock;
  final int fullmoveNumber;

  /// Zobrist hash of placement, side to move and castling rights.
  final int hash;

  /// The position before [lastMove], or null at the start of the history.
  final GameState? previous;

  /// The move that produced this position.
  final Move? lastMove;

  /// The piece on [square], or null if empty.
  Piece? pieceAt(int square) => Piece.fromCode(_board[square]);

  /// Signed packed code on [square] (see [Piece.code]).
  int codeAt(int square) => _board[square];

  /// A read-only view of the packed board, for search code.
  late final Int8List board = _board.asUnmodifiableView();

  /// All legal moves for [sideToMove].
  late final List<Move> legalMoves = List.unmodifiable(
    Rules.generateLegal(_board, sideToMove, castlingRights),
  );

  /// Legal moves of the piece on [square].
  List<Move> legalMovesFrom(int square) => [
    for (final move in legalMoves)
      if (move.from == square) move,
  ];

  /// The generated legal move equal to [move] (same squares and promotion),
  /// or null if [move] is illegal.
  Move? findLegal(Move move) {
    for (final legal in legalMoves) {
      if (legal == move) return legal;
    }
    return null;
  }

  bool isLegal(Move move) => findLegal(move) != null;

  /// Square of [side]'s king.
  int kingSquare(Side side) => Rules.findKing(_board, side);

  /// Whether [sideToMove] is in check.
  late final bool isCheck = Rules.isInCheck(_board, sideToMove);

  /// How many times this exact position (placement, side to move, castling
  /// rights) has occurred, including now, since the last irreversible move.
  late final int repetitionCount = _countRepetitions();

  late final GameStatus status = _computeStatus();

  bool get isGameOver => status.isGameOver;

  /// The winner after checkmate, otherwise null.
  Side? get winner =>
      status == GameStatus.checkmate ? sideToMove.opponent : null;

  bool get canUndo => previous != null;

  /// The position before the last move.
  GameState undo() {
    final before = previous;
    if (before == null) throw StateError('Nothing to undo');
    return before;
  }

  /// Moves from the start of the history to this position, oldest first.
  List<Move> get moveHistory {
    final moves = <Move>[];
    GameState? state = this;
    while (state != null) {
      final move = state.lastMove;
      if (move == null) break;
      moves.add(move);
      state = state.previous;
    }
    return moves.reversed.toList(growable: false);
  }

  /// Plays [move] and returns the resulting snapshot plus move details.
  ///
  /// Throws [StateError] if the game is over and [ArgumentError] if [move] is
  /// not legal here.
  MoveResult applyMove(Move move) {
    if (isGameOver) throw StateError('The game is over (${status.name})');
    final legal = findLegal(move);
    if (legal == null) {
      throw ArgumentError.value(move, 'move', 'Illegal move in ${toFen()}');
    }
    final side = sideToMove;
    final board = Int8List.fromList(_board);
    final moving = board[legal.from];
    var hash = this.hash;
    Piece? captured;
    int? rookFrom, rookTo;

    if (legal.isCastling) {
      final (from, to) = Rules.castlingRookSquares(
        side,
        kingside: legal.isKingsideCastle,
      );
      rookFrom = from;
      rookTo = to;
      final rook = board[from];
      hash ^=
          Zobrist.piece(moving, legal.from) ^ Zobrist.piece(moving, legal.to);
      hash ^= Zobrist.piece(rook, from) ^ Zobrist.piece(rook, to);
    } else {
      final target = board[legal.to];
      if (target != 0) {
        captured = Piece.fromCode(target);
        hash ^= Zobrist.piece(target, legal.to);
      }
      final placed = Rules.placedCode(moving, legal, side);
      hash ^=
          Zobrist.piece(moving, legal.from) ^ Zobrist.piece(placed, legal.to);
    }
    Rules.playOnBoard(board, legal, side);

    final rights = Rules.castlingAfter(castlingRights, legal);
    hash ^= Zobrist.castling(castlingRights) ^ Zobrist.castling(rights);
    hash ^= Zobrist.blackToMove;

    final movedPiece = Piece.fromCode(moving)!;
    final resetsClock = movedPiece.kind == PieceKind.pawn || captured != null;
    final next = GameState._(
      board,
      sideToMove: side.opponent,
      castlingRights: rights,
      halfmoveClock: resetsClock ? 0 : halfmoveClock + 1,
      fullmoveNumber: side == Side.black ? fullmoveNumber + 1 : fullmoveNumber,
      hash: hash,
      previous: this,
      lastMove: legal,
    );
    return MoveResult(
      state: next,
      move: legal,
      movedPiece: movedPiece,
      placedPiece: next.pieceAt(legal.to)!,
      capturedPiece: captured,
      transformedToKnight: legal.isKnightForge,
      rookFrom: rookFrom,
      rookTo: rookTo,
      san: Notation.san(this, legal, next),
    );
  }

  /// Canonical 6×8 FEN of this position.
  String toFen() => FenData(
    board: _board,
    sideToMove: sideToMove,
    castlingRights: castlingRights,
    halfmoveClock: halfmoveClock,
    fullmoveNumber: fullmoveNumber,
  ).format();

  int _countRepetitions() {
    var count = 1;
    // Only positions with the same side to move (2 plies apart) and inside
    // the reversible window since the last capture/pawn move can repeat.
    var plies = 2;
    for (
      var s = previous?.previous;
      s != null && plies <= halfmoveClock;
      s = s.previous?.previous, plies += 2
    ) {
      if (s.hash == hash) count++;
    }
    return count;
  }

  GameStatus _computeStatus() {
    if (legalMoves.isEmpty) {
      return isCheck ? GameStatus.checkmate : GameStatus.stalemate;
    }
    if (Rules.hasInsufficientMaterial(_board)) {
      return GameStatus.drawByInsufficientMaterial;
    }
    if (halfmoveClock >= 100) return GameStatus.drawByFiftyMoveRule;
    if (repetitionCount >= 3) return GameStatus.drawByThreefoldRepetition;
    return GameStatus.inProgress;
  }

  @override
  String toString() => 'GameState(${toFen()})';
}

/// Everything the UI needs to animate and describe a played move.
final class MoveResult {
  const MoveResult({
    required this.state,
    required this.move,
    required this.movedPiece,
    required this.placedPiece,
    required this.capturedPiece,
    required this.transformedToKnight,
    required this.rookFrom,
    required this.rookTo,
    required this.san,
  });

  /// The position after the move.
  final GameState state;

  /// The fully-flagged legal move that was played.
  final Move move;

  /// The piece that moved (a Pawn for promotions and Knight forges).
  final Piece movedPiece;

  /// The piece now standing on [Move.to].
  final Piece placedPiece;

  final Piece? capturedPiece;

  /// True when a pawn captured and became a Knight (drives the forge FX).
  final bool transformedToKnight;

  /// Rook squares for castling moves, otherwise null.
  final int? rookFrom;
  final int? rookTo;

  /// Standard algebraic notation, e.g. `cxd5=N+`, `O-O-O`, `b8=Q#`.
  final String san;

  bool get isCheck => state.isCheck;
  GameStatus get status => state.status;
  PieceKind? get promotion => move.promotion;
  bool get isCastling => move.isCastling;
  bool get isCapture => capturedPiece != null;

  @override
  String toString() => 'MoveResult($san)';
}
