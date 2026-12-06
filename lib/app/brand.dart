/// KnightOut brand kit (always spelled "KnightOut").
abstract final class Brand {
  static const String name = 'KnightOut';

  /// 1024 px square logo; also the source of the Android launcher icons
  /// (see `tool/generate_launcher_icons.dart`).
  static const String logo = 'assets/brand/knightout_logo_1024.png';

  /// Wordmark in brand gold, for dark surfaces.
  static const String wordmarkGold = 'assets/brand/knightout_wordmark_gold.svg';

  /// Wordmark in white.
  static const String wordmarkWhite =
      'assets/brand/knightout_wordmark_white.svg';

  /// Width / height of the wordmark artwork (viewBox 1994 × 421).
  static const double wordmarkAspectRatio = 1994 / 421;
}
