import 'package:flutter/foundation.dart';
import 'package:knightout/engine/engine.dart';

/// Owns the pass-and-play game and the board orientation.
///
/// Every change goes through [state], so the board animates any transition
/// by comparing snapshots: a state whose `previous` is the shown one is a
/// move, the shown state's `previous` is an undo, anything else (new game,
/// restore) is shown without animation.
class GameController {
  GameController([GameState? initial])
    : state = ValueNotifier(initial ?? GameState.initial());

  /// The current immutable snapshot.
  final ValueNotifier<GameState> state;

  /// Whether Black's back rank is drawn at the bottom.
  final ValueNotifier<bool> flipped = ValueNotifier(false);

  GameState get current => state.value;

  bool get canUndo => current.canUndo;

  /// Plays a legal [move]; throws like [GameState.applyMove] otherwise.
  MoveResult play(Move move) {
    final result = current.applyMove(move);
    state.value = result.state;
    return result;
  }

  /// Takes back the last move, if any.
  void undo() {
    if (canUndo) state.value = current.undo();
  }

  /// Starts a new game and returns the abandoned one (for "Undo").
  GameState newGame() {
    final abandoned = current;
    state.value = GameState.initial();
    return abandoned;
  }

  /// Shows [snapshot] again, e.g. to bring back an abandoned game.
  void restore(GameState snapshot) => state.value = snapshot;

  void flip() => flipped.value = !flipped.value;

  void dispose() {
    state.dispose();
    flipped.dispose();
  }
}
