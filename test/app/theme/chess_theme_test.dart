import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/app/theme/chess_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Sapphire & Champagne tokens', () {
    test('have the specified values', () {
      final tokens = <String, (Color, int)>{
        'squareDark': (ChessTheme.squareDark, 0xFF5678A0),
        'squareLight': (ChessTheme.squareLight, 0xFFEFD69A),
        'pieceBlackRef': (ChessTheme.pieceBlackRef, 0xFF171717),
        'pieceWhiteRef': (ChessTheme.pieceWhiteRef, 0xFFF9EDDA),
        'surface': (ChessTheme.surface, 0xFF101B2C),
        'frame': (ChessTheme.frame, 0xFF26384D),
        'coordinateOnDark': (ChessTheme.coordinateOnDark, 0xFFFFFFFF),
        'coordinateOnLight': (ChessTheme.coordinateOnLight, 0xFF233044),
        'markerDark': (ChessTheme.markerDark, 0xFF101820),
        'markerLight': (ChessTheme.markerLight, 0xFFFFFFFF),
        'check': (ChessTheme.check, 0xFFC83F50),
      };
      tokens.forEach((name, token) {
        final (color, argb) = token;
        expect(color.toARGB32(), argb, reason: name);
      });
    });

    test('the board palette is made of the same tokens', () {
      const palette = ChessTheme.boardPalette;
      expect(palette.squareDark, ChessTheme.squareDark);
      expect(palette.squareLight, ChessTheme.squareLight);
      expect(palette.frame, ChessTheme.frame);
      expect(palette.surface, ChessTheme.surface);
      expect(palette.coordinateOnDark, ChessTheme.coordinateOnDark);
      expect(palette.coordinateOnLight, ChessTheme.coordinateOnLight);
      expect(palette.markerDark, ChessTheme.markerDark);
      expect(palette.markerLight, ChessTheme.markerLight);
      expect(palette.check, ChessTheme.check);
      // Contrast pairs: white on sapphire, dark on champagne.
      expect(palette.coordinate(dark: true), ChessTheme.coordinateOnDark);
      expect(palette.coordinate(dark: false), ChessTheme.coordinateOnLight);
      expect(palette.marker(dark: true), ChessTheme.markerLight);
      expect(palette.marker(dark: false), ChessTheme.markerDark);
    });

    test('drive the dark Material theme', () {
      final theme = ChessTheme.theme;
      expect(theme.brightness, Brightness.dark);
      expect(theme.scaffoldBackgroundColor, ChessTheme.surface);
      expect(theme.colorScheme.surface, ChessTheme.surface);
      expect(theme.colorScheme.primary, ChessTheme.squareLight);
      expect(theme.colorScheme.error, ChessTheme.check);
    });
  });

  group('colour values live only in chess_theme.dart', () {
    const themeFile = 'lib/app/theme/chess_theme.dart';

    test('no other UI file writes a colour', () {
      final colourLiteral = RegExp(
        r'\bColor\s*\(|\bColor\.from|\bColors\.|\b0x[0-9A-Fa-f]{8}\b|#[0-9A-Fa-f]{6}\b',
      );
      final offenders = <String>[];
      for (final dir in ['lib/app', 'lib/board']) {
        for (final entity in Directory(dir).listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          if (entity.path.replaceAll(r'\', '/') == themeFile) continue;
          final lines = entity.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            if (colourLiteral.hasMatch(lines[i])) {
              offenders.add('${entity.path}:${i + 1}: ${lines[i].trim()}');
            }
          }
        }
      }
      expect(offenders, isEmpty);
    });

    test('each hex value is written once', () {
      final source = File(themeFile).readAsStringSync();
      final hexes = [
        for (final match in RegExp(r'0x[0-9A-Fa-f]{8}').allMatches(source))
          match[0]!.toUpperCase(),
      ];
      expect(hexes, isNotEmpty);
      expect(hexes.toSet(), hasLength(hexes.length));
    });
  });
}
