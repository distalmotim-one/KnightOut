import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib/engine has zero Flutter imports (pure Dart only)', () {
    final offenders = <String>[];
    final forbidden = RegExp(
      r'''import\s+['"](package:(flutter|material_ui)[^'"]*|dart:ui)['"]''',
    );
    for (final entity in Directory('lib/engine').listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        if (forbidden.hasMatch(entity.readAsStringSync())) {
          offenders.add(entity.path);
        }
      }
    }
    expect(offenders, isEmpty);
  });
}
