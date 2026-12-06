// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

import 'dart:typed_data';

import 'piece.dart';
import 'square.dart';

/// Deterministic 64-bit Zobrist keys for position hashing.
///
/// A position's identity for repetition purposes is: piece placement, side to
/// move and castling rights (KnightOut has no en passant).
abstract final class Zobrist {
  static const int _pieceKeys = 12 * Square.count;

  // One SplitMix64 stream: [piece-square keys..., 4 castling bits, side key].
  static final List<int> _keys = _splitMix64(_pieceKeys + 4 + 1);

  /// XORed in when Black is to move.
  static final int blackToMove = _keys[_pieceKeys + 4];

  static final List<int> _castling = List<int>.generate(16, (rights) {
    var key = 0;
    for (var bit = 0; bit < 4; bit++) {
      if (rights & (1 << bit) != 0) key ^= _keys[_pieceKeys + bit];
    }
    return key;
  }, growable: false);

  /// Key for a signed piece [code] standing on [square].
  static int piece(int code, int square) {
    final kindIndex = code > 0 ? code - 1 : 5 - code; // white 0..5, black 6..11
    return _keys[kindIndex * Square.count + square];
  }

  /// Key for a castling-rights bitmask (0..15).
  static int castling(int rights) => _castling[rights];

  /// Full hash computed from scratch.
  static int hashOf(Int8List board, Side sideToMove, int castlingRights) {
    var hash = castling(castlingRights);
    if (sideToMove == Side.black) hash ^= blackToMove;
    for (var square = 0; square < Square.count; square++) {
      final code = board[square];
      if (code != 0) hash ^= piece(code, square);
    }
    return hash;
  }

  // Fixed seed: keys are identical across runs and devices.
  static List<int> _splitMix64(int count) {
    var state = 0x4B6E696768744F75; // "KnightOu"
    return List<int>.generate(count, (_) {
      state += 0x9E3779B97F4A7C15;
      var z = state;
      z = (z ^ (z >>> 30)) * 0xBF58476D1CE4E5B9;
      z = (z ^ (z >>> 27)) * 0x94D049BB133111EB;
      return z ^ (z >>> 31);
    }, growable: false);
  }
}
