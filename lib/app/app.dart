import 'package:flutter/services.dart';
import 'package:knightout/app/brand.dart';
import 'package:knightout/app/game_screen.dart';
import 'package:knightout/app/splash_screen.dart';
import 'package:knightout/app/theme/chess_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Root widget of KnightOut: the animated splash, then the board.
class KnightOutApp extends StatelessWidget {
  const KnightOutApp({super.key, this.home});

  /// Replaces the splash → game flow (tests).
  final Widget? home;

  /// Edge-to-edge (mandatory on Android 15+) with transparent bars.
  static void configureSystemUi() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(ChessTheme.systemUi);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Brand.name,
      debugShowCheckedModeBanner: false,
      theme: ChessTheme.theme,
      darkTheme: ChessTheme.theme,
      themeMode: ThemeMode.dark,
      home: home ?? const SplashScreen(next: GameScreen()),
    );
  }
}
