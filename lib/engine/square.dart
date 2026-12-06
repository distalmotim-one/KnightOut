// Pure Dart only: NEVER import package:flutter/* (or dart:ui) in lib/engine/.

/// Geometry of the 6×8 KnightOut board.
///
/// Squares are plain `int` indices `0..47`: `index = rank * 6 + file`, where
/// `file` 0..5 is a..f and `rank` 0..7 is 1..8. So `a1 = 0`, `f1 = 5`,
/// `a8 = 42`, `f8 = 47`.
abstract final class Square {
  static const int files = 6;
  static const int ranks = 8;
  static const int count = files * ranks;

  static const String fileLetters = 'abcdef';

  // Named squares used by castling and tests.
  static const int a1 = 0, b1 = 1, c1 = 2, d1 = 3, e1 = 4, f1 = 5;
  static const int a8 = 42, b8 = 43, c8 = 44, d8 = 45, e8 = 46, f8 = 47;

  /// Index of the square at zero-based [file] and [rank].
  static int at(int file, int rank) => rank * files + file;

  static int fileOf(int square) => square % files;

  static int rankOf(int square) => square ~/ files;

  /// Whether zero-based ([file], [rank]) lies on the board.
  static bool isOnBoard(int file, int rank) =>
      file >= 0 && file < files && rank >= 0 && rank < ranks;

  /// Dark squares have an even file+rank sum, so `a1` is dark and `f1` light.
  static bool isDark(int square) => (fileOf(square) + rankOf(square)).isEven;

  /// Algebraic name, e.g. `a1`.
  static String name(int square) {
    RangeError.checkValueInInterval(square, 0, count - 1, 'square');
    return '${fileLetters[fileOf(square)]}${rankOf(square) + 1}';
  }

  /// Parses an algebraic name such as `c4`.
  static int parse(String name) {
    if (name.length != 2) {
      throw FormatException('Invalid square name', name);
    }
    final file = fileLetters.indexOf(name[0]);
    final rank = int.tryParse(name[1]);
    if (file < 0 || rank == null || rank < 1 || rank > ranks) {
      throw FormatException('Invalid square name', name);
    }
    return at(file, rank - 1);
  }
}
