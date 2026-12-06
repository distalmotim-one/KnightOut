import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/app/app.dart';

void main() {
  testWidgets('home screen shows the KnightOut title', (tester) async {
    await tester.pumpWidget(const KnightOutApp());
    expect(find.text('KnightOut'), findsOneWidget);
  });
}
