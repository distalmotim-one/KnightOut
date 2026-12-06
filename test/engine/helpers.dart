import 'dart:typed_data';

import 'package:knightout/engine/engine.dart';

/// Square index from an algebraic name, e.g. `sq('d1')`.
int sq(String name) => Square.parse(name);

/// Plays one UCI move (e.g. `c2c4`, `b7b8q`).
MoveResult play(GameState state, String uci) =>
    state.applyMove(Move.parse(uci));

/// Plays a sequence of UCI moves and returns the final state.
GameState playAll(GameState state, Iterable<String> moves) {
  var current = state;
  for (final uci in moves) {
    current = play(current, uci).state;
  }
  return current;
}

/// Target square names reachable by the piece on [from].
Set<String> targetsFrom(GameState state, String from) => {
  for (final move in state.legalMovesFrom(sq(from))) Square.name(move.to),
};

/// Leaf-node count of the legal move tree (standard perft).
int perft(GameState state, int depth) {
  if (depth == 0) return 1;
  final moves = state.legalMoves;
  if (depth == 1) return moves.length;
  var nodes = 0;
  for (final move in moves) {
    nodes += perft(state.applyMove(move).state, depth - 1);
  }
  return nodes;
}

List<Move> castlingMoves(GameState state) => [
  for (final move in state.legalMoves)
    if (move.isCastling) move,
];

/// Move-tree perft on the raw board API (ignores draw rules, like standard
/// perft). Used for regression values cross-checked against an independent
/// reference implementation.
int perftRaw(GameState state, int depth) => _perft(
  Int8List.fromList(state.board),
  state.sideToMove,
  state.castlingRights,
  depth,
);

int _perft(Int8List board, Side side, int rights, int depth) {
  final moves = Rules.generateLegal(board, side, rights);
  if (depth == 1) return moves.length;
  var nodes = 0;
  for (final move in moves) {
    final child = Int8List.fromList(board);
    Rules.playOnBoard(child, move, side);
    nodes += _perft(
      child,
      side.opponent,
      Rules.castlingAfter(rights, move),
      depth - 1,
    );
  }
  return nodes;
}
