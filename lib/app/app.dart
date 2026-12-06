import 'package:flutter/services.dart';
import 'package:knightout/app/home_screen.dart';
import 'package:knightout/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Root widget of KnightOut.
class KnightOutApp extends StatelessWidget {
  const KnightOutApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Edge-to-edge: draw behind system bars (mandatory on Android 15+).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    return MaterialApp(
      title: 'KnightOut',
      debugShowCheckedModeBanner: false,
      theme: KnightOutTheme.dark(),
      darkTheme: KnightOutTheme.dark(),
      themeMode: ThemeMode.dark,
      home: const HomeScreen(),
    );
  }
}
