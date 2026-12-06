import 'package:material_ui/material_ui.dart';

/// Central place for KnightOut colors and [ThemeData].
abstract final class KnightOutTheme {
  static const Color background = Color(0xFF0E1116);
  static const Color surface = Color(0xFF171C24);
  static const Color accent = Color(0xFFE0A93B);

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: Brightness.dark,
      surface: surface,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
    );
  }
}
