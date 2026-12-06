import 'package:flutter/services.dart';
import 'package:knightout/board/board_palette.dart';
import 'package:material_ui/material_ui.dart';

/// KnightOut "Sapphire & Champagne" design tokens.
///
/// This is the only file in `lib/` that may write a colour value; everything
/// else refers to these tokens by name (enforced by
/// `test/app/theme/chess_theme_test.dart`). Each hex value appears once.
abstract final class ChessTheme {
  static const Color _white = Color(0xFFFFFFFF);
  static const Color _transparent = Color(0x00000000);

  // Board.

  /// Sapphire: dark squares (a1 and f8 are dark).
  static const Color squareDark = Color(0xFF5678A0);

  /// Champagne: light squares (f1 and a8 are light).
  static const Color squareLight = Color(0xFFEFD69A);

  // Kosal piece art, for reference only: pieces are drawn from the official
  // SVGs and are never tinted with these.

  /// Fill of the black Kosal pieces (reference only).
  static const Color pieceBlackRef = Color(0xFF171717);

  /// Fill of the white Kosal pieces (reference only).
  static const Color pieceWhiteRef = Color(0xFFF9EDDA);

  // Chrome.

  /// Midnight Slate: app background, splash and launcher icon background.
  static const Color surface = Color(0xFF101B2C);

  /// 1–2 lp board frame, raised surfaces.
  static const Color frame = Color(0xFF26384D);

  // Contrast pairs.

  /// Coordinates on sapphire squares.
  static const Color coordinateOnDark = _white;

  /// Coordinates on champagne squares.
  static const Color coordinateOnLight = Color(0xFF233044);

  /// Markers on champagne squares; fill of legal-move dots.
  static const Color markerDark = Color(0xFF101820);

  /// Markers on sapphire squares.
  static const Color markerLight = _white;

  // States and effects.

  /// Crimson check ring and badge.
  static const Color check = Color(0xFFC83F50);

  /// Brand gold of the KnightOut logo and wordmark, used by the forge burst.
  static const Color forgeGold = Color(0xFFFCBB01);

  /// The board's slice of the tokens.
  static const BoardPalette boardPalette = BoardPalette(
    squareDark: squareDark,
    squareLight: squareLight,
    frame: frame,
    surface: surface,
    coordinateOnDark: coordinateOnDark,
    coordinateOnLight: coordinateOnLight,
    markerDark: markerDark,
    markerLight: markerLight,
    check: check,
    forgeGold: forgeGold,
  );

  /// Text on [surface].
  static const Color text = pieceWhiteRef;

  /// Secondary text on [surface].
  static Color get textMuted => text.withValues(alpha: 0.68);

  /// Edge-to-edge system bars: transparent, with light icons.
  static const SystemUiOverlayStyle systemUi = SystemUiOverlayStyle(
    statusBarColor: _transparent,
    statusBarBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: _transparent,
    systemNavigationBarDividerColor: _transparent,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarContrastEnforced: false,
  );

  /// The app theme (KnightOut is dark-only).
  static final ThemeData theme = materialTheme();

  static ThemeData materialTheme() {
    const scheme = ColorScheme.dark(
      primary: squareLight,
      onPrimary: surface,
      primaryContainer: frame,
      onPrimaryContainer: squareLight,
      secondary: squareDark,
      onSecondary: markerLight,
      error: check,
      onError: markerLight,
      surface: surface,
      onSurface: text,
      surfaceContainerLowest: surface,
      surfaceContainerLow: frame,
      surfaceContainer: frame,
      surfaceContainerHigh: frame,
      surfaceContainerHighest: frame,
      outline: squareDark,
      outlineVariant: frame,
      inverseSurface: pieceWhiteRef,
      onInverseSurface: surface,
      inversePrimary: squareDark,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: surface,
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: frame,
        contentTextStyle: TextStyle(color: text),
        actionTextColor: squareLight,
        behavior: SnackBarBehavior.floating,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: squareLight,
          disabledForegroundColor: text.withValues(alpha: 0.32),
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
      ),
    );
  }
}
