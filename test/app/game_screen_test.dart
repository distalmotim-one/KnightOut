import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/app/app.dart';
import 'package:knightout/app/brand.dart';
import 'package:knightout/app/game_screen.dart';
import 'package:knightout/board/chess_board.dart';
import 'package:knightout/engine/engine.dart';
import 'package:material_ui/material_ui.dart';

int sq(String name) => Square.parse(name);

Future<ChessBoardState> pumpGame(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
  String? fen,
}) async {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3
    ..padding = const FakeViewPadding(top: 24 * 3, bottom: 24 * 3)
    ..viewPadding = const FakeViewPadding(top: 24 * 3, bottom: 24 * 3);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    KnightOutApp(
      home: GameScreen(
        key: UniqueKey(),
        initialState: fen == null ? null : GameState.fromFen(fen),
      ),
    ),
  );
  await tester.pump(); // pieces loaded
  return tester.state<ChessBoardState>(find.byType(ChessBoard));
}

Future<void> tapSquare(
  WidgetTester tester,
  ChessBoardState board,
  String name,
) async {
  await tester.tapAt(board.globalCenterOf(sq(name)));
  await tester.pump();
}

void main() {
  testWidgets('shows the wordmark, the board and whose turn it is', (
    tester,
  ) async {
    await pumpGame(tester);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is SvgPicture &&
            widget.semanticsLabel == Brand.name &&
            widget.bytesLoader.toString().contains(Brand.wordmarkGold),
      ),
      findsOneWidget,
    );
    expect(find.byType(ChessBoard), findsOneWidget);
    expect(find.text('White to move'), findsOneWidget);
  });

  group('fits 320–430 lp without overflow', () {
    const sizes = [Size(320, 568), Size(375, 667), Size(430, 932)];
    // Black in check after a long SAN, then a finished game.
    const busy = 'r2k1r/pp1p1p/2p1p1/1P1Q2/6/6/P1PPPP/RB1K1R w KQkq - 0 99';
    for (final size in sizes) {
      for (final textScale in [1.0, 1.3]) {
        testWidgets('${size.width.toInt()} × ${size.height.toInt()}, '
            'text ×$textScale', (tester) async {
          final board = await pumpGame(
            tester,
            size: size,
            textScale: textScale,
            fen: busy,
          );
          expect(board.geometry.size.width, lessThanOrEqualTo(size.width - 16));
          await tapSquare(tester, board, 'b5');
          await tapSquare(tester, board, 'c6'); // forges a checking knight
          await tester.pumpAndSettle();
          expect(find.text('Check'), findsOneWidget);
          expect(find.text('99. bxc6=N+'), findsOneWidget);

          await pumpGame(
            tester,
            size: size,
            textScale: textScale,
            fen: '3k2/2ppp1/6/6/6/6/6/R2K2 w - - 0 1',
          );
          final mate = tester.state<ChessBoardState>(find.byType(ChessBoard));
          await tapSquare(tester, mate, 'a1');
          await tapSquare(tester, mate, 'a8');
          await tester.pumpAndSettle();
          expect(find.text('Checkmate'), findsOneWidget);
          expect(find.text('White wins'), findsOneWidget);
          // Any overflow would have failed the test with a FlutterError.
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('Undo, Flip and New game (with undo)', (tester) async {
    final board = await pumpGame(tester);
    await tapSquare(tester, board, 'c2');
    await tapSquare(tester, board, 'c4');
    await tester.pumpAndSettle();
    expect(find.text('Black to move'), findsOneWidget);
    expect(find.text('1. c4'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('White to move'), findsOneWidget);
    expect(find.text('1. c4'), findsNothing);
    expect(board.shownState.pieceAt(sq('c2'))?.kind, PieceKind.pawn);

    await tester.tap(find.text('Flip'));
    await tester.pump();
    expect(board.geometry.flipped, isTrue);
    await tester.tap(find.text('Flip'));
    await tester.pump();
    expect(board.geometry.flipped, isFalse);

    await tapSquare(tester, board, 'd2');
    await tapSquare(tester, board, 'd3');
    await tester.pumpAndSettle();
    await tester.tap(find.text('New game'));
    await tester.pumpAndSettle();
    expect(board.shownState.moveHistory, isEmpty);
    expect(find.text('New game started'), findsOneWidget);
    await tester.tap(find.text('Undo').last);
    await tester.pumpAndSettle();
    expect(board.shownState.moveHistory.map((m) => m.uci), ['d2d3']);
  });

  testWidgets('the result banner starts a new game', (tester) async {
    final board = await pumpGame(
      tester,
      // Qc5-c7 takes a7, b7 and b8 from the king on a8 without checking it.
      fen: 'k5/6/6/2Q3/6/6/6/5K w - - 0 1',
    );
    await tapSquare(tester, board, 'c5');
    await tapSquare(tester, board, 'c7');
    await tester.pumpAndSettle();
    expect(find.text('Stalemate'), findsOneWidget);
    await tester.tap(
      find
          .descendant(
            of: find.byType(TextButton),
            matching: find.text('New game'),
          )
          .first,
    );
    await tester.pumpAndSettle();
    expect(find.text('White to move'), findsOneWidget);
  });
}
