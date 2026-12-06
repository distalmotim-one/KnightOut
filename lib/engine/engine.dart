// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

/// KnightOut rules engine: a 6×8 chess variant where knights are removed
/// from the start and every pawn capture forges a Knight.
library;

export 'fen.dart';
export 'game_state.dart';
export 'move.dart';
export 'notation.dart';
export 'piece.dart';
export 'rules.dart';
export 'square.dart';
export 'zobrist.dart';
