import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib/engine is pure Dart (no Flutter, no dart:ui, no packages)', () {
    final import = RegExp(r'''^\s*(?:import|export)\s+['"]([^'"]+)['"]''');
    final offenders = <String>[];
    for (final entity in Directory('lib/engine').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      for (final line in entity.readAsLinesSync()) {
        final uri = import.firstMatch(line)?.group(1);
        if (uri == null) continue;
        final allowed =
            (uri.startsWith('dart:') && uri != 'dart:ui') ||
            uri.startsWith('package:knightout/engine/') ||
            !uri.contains(':');
        if (!allowed) offenders.add('${entity.path}: $uri');
      }
    }
    expect(offenders, isEmpty);
  });

  test('dependency direction is app → board → engine', () {
    final offenders = <String>[];
    void check(String dir, List<String> forbidden) {
      for (final entity in Directory(dir).listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = entity.readAsStringSync();
        for (final layer in forbidden) {
          if (source.contains('package:knightout/$layer/')) {
            offenders.add('${entity.path} imports $layer');
          }
        }
      }
    }

    check('lib/engine', ['board', 'app']);
    check('lib/board', ['app']);
    expect(offenders, isEmpty);
  });
}
