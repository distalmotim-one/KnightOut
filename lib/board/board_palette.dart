import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Colours the board layers paint with.
///
/// The board never spells out a colour value itself: the app builds this
/// palette from its design tokens (`ChessTheme.boardPalette` in
/// `lib/app/theme/chess_theme.dart`), which keeps `lib/board` free of any
/// import from `lib/app`.
@immutable
final class BoardPalette {
  const BoardPalette({
    required this.squareDark,
    required this.squareLight,
    required this.frame,
    required this.surface,
    required this.coordinateOnDark,
    required this.coordinateOnLight,
    required this.markerDark,
    required this.markerLight,
    required this.check,
    required this.forgeGold,
  });

  /// Sapphire squares (a1 is dark).
  final Color squareDark;

  /// Champagne squares.
  final Color squareLight;

  /// Thin frame around the board.
  final Color frame;

  /// App surface, used for the promotion scrim.
  final Color surface;

  /// Coordinate text drawn on a dark square.
  final Color coordinateOnDark;

  /// Coordinate text drawn on a light square.
  final Color coordinateOnLight;

  /// Marker colour for light squares (and the fill of legal-move dots).
  final Color markerDark;

  /// Marker colour for dark squares.
  final Color markerLight;

  /// Check ring and badge.
  final Color check;

  /// Burst and ring of the Pawn → Knight forge effect.
  final Color forgeGold;

  /// Square fill for a square of the given shade.
  Color square({required bool dark}) => dark ? squareDark : squareLight;

  /// Coordinate colour that contrasts with a square of the given shade.
  Color coordinate({required bool dark}) =>
      dark ? coordinateOnDark : coordinateOnLight;

  /// Marker colour that contrasts with a square of the given shade.
  Color marker({required bool dark}) => dark ? markerLight : markerDark;

  @override
  bool operator ==(Object other) =>
      other is BoardPalette &&
      other.squareDark == squareDark &&
      other.squareLight == squareLight &&
      other.frame == frame &&
      other.surface == surface &&
      other.coordinateOnDark == coordinateOnDark &&
      other.coordinateOnLight == coordinateOnLight &&
      other.markerDark == markerDark &&
      other.markerLight == markerLight &&
      other.check == check &&
      other.forgeGold == forgeGold;

  @override
  int get hashCode => Object.hash(
    squareDark,
    squareLight,
    frame,
    surface,
    coordinateOnDark,
    coordinateOnLight,
    markerDark,
    markerLight,
    check,
    forgeGold,
  );
}
