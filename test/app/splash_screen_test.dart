import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/app/app.dart';
import 'package:knightout/app/brand.dart';
import 'package:knightout/app/splash_screen.dart';
import 'package:material_ui/material_ui.dart';

const _next = Text('next screen');

Future<void> pumpSplash(WidgetTester tester) =>
    tester.pumpWidget(const KnightOutApp(home: SplashScreen(next: _next)));

/// The logo (its `Semantics` wrapper), and the gold wordmark.
final _logo = find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == Brand.name,
);
final _wordmark = find.byType(SvgPicture);

/// Opacity of the nearest fade around [finder].
double opacityOf(WidgetTester tester, Finder finder) => tester
    .widget<FadeTransition>(
      find.ancestor(of: finder, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

void main() {
  testWidgets('logo and wordmark enter, then it moves on after ~1.3 s', (
    tester,
  ) async {
    await pumpSplash(tester);
    expect(_logo, findsOneWidget);
    expect(opacityOf(tester, _logo), 0);
    expect(opacityOf(tester, _wordmark), 0);
    // Screen readers get the name even while the logo is still transparent.
    expect(find.bySemanticsLabel(Brand.name), findsOneWidget);

    await tester.pump(SplashScreen.wordmarkDelay);
    expect(opacityOf(tester, _logo), greaterThan(0.5));
    expect(opacityOf(tester, _wordmark), 0);

    await tester.pump(const Duration(milliseconds: 250)); // 450 ms
    expect(opacityOf(tester, _logo), 1);
    expect(opacityOf(tester, _wordmark), 1);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('next screen'), findsNothing);

    await tester.pump(const Duration(milliseconds: 600)); // 1.3 s
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('next screen'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('a tap skips it at once', (tester) async {
    await pumpSplash(tester);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byType(SplashScreen));
    await tester.pumpAndSettle();
    expect(find.text('next screen'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('reduced motion: shown still, instant transition', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpSplash(tester);
    expect(opacityOf(tester, _logo), 1);
    expect(opacityOf(tester, _wordmark), 1);

    await tester.tap(find.byType(SplashScreen));
    await tester.pump();
    // No fade: the next screen is fully there on the very next frame.
    expect(find.text('next screen'), findsOneWidget);
    await tester.pump();
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('the app opens on the splash and reaches the board', (
    tester,
  ) async {
    await tester.pumpWidget(const KnightOutApp());
    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.pump(SplashScreen.logoDuration);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.text('White to move'), findsOneWidget);
  });
}
