import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/app/app.dart';
import 'package:knightout/app/theme/chess_theme.dart';
import 'package:knightout/board/board_scene.dart';
import 'package:knightout/board/chess_board.dart';
import 'package:knightout/board/game_controller.dart';
import 'package:knightout/board/kosal_pieces.dart';
import 'package:knightout/engine/engine.dart';
import 'package:material_ui/material_ui.dart';

int sq(String name) => Square.parse(name);

final _shotKey = GlobalKey();

/// Pumps a board for [fen] inside the real app theme.
Future<(GameController, ChessBoardState)> pumpBoard(
  WidgetTester tester, {
  String? fen,
  Size size = const Size(390, 560),
}) async {
  tester.view
    ..physicalSize = size * 2
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  final controller = GameController(
    fen == null ? null : GameState.fromFen(fen),
  );
  final pieces = await PieceSet.load();
  await tester.pumpWidget(
    RepaintBoundary(
      key: _shotKey,
      child: KnightOutApp(
        home: Scaffold(
          body: ChessBoard(
            controller: controller,
            palette: ChessTheme.boardPalette,
            pieceSet: pieces,
          ),
        ),
      ),
    ),
  );
  return (controller, tester.state<ChessBoardState>(find.byType(ChessBoard)));
}

Future<void> tapSquare(
  WidgetTester tester,
  ChessBoardState board,
  String name,
) async {
  await tester.tapAt(board.globalCenterOf(sq(name)));
  await tester.pump();
}

/// Records the haptic feedback types the board asks for.
List<String> recordHaptics(WidgetTester tester) {
  final haptics = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        haptics.add(call.arguments as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return haptics;
}

Set<String> targets(ChessBoardState board, int kind) => {
  for (var square = 0; square < Square.count; square++)
    if (board.scene.targets[square] == kind) Square.name(square),
};

void main() {
  group('rendering', () {
    testWidgets('6 × 8 square cells: a1/f8 sapphire, f1/a8 champagne', (
      tester,
    ) async {
      final (controller, board) = await pumpBoard(
        tester,
        fen: '2k3/6/6/6/6/6/6/2K3 w - - 0 1',
      );
      final size = board.geometry.size;
      expect(size.width / size.height, 6 / 8);
      // Whole device pixels per square: crisp edges, no seams.
      final devicePixels = board.geometry.cell * 2;
      expect(devicePixels, devicePixels.roundToDouble());

      Future<Map<String, Color>> sample() async {
        final colors = <String, Color>{};
        await tester.runAsync(() async {
          final boundary =
              _shotKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final data = (await image.toByteData())!;
          for (final name in ['a1', 'f1', 'a8', 'f8']) {
            final point = board.globalCenterOf(sq(name)) * 2;
            final offset =
                (point.dy.round() * image.width + point.dx.round()) * 4;
            colors[name] = Color.fromARGB(
              data.getUint8(offset + 3),
              data.getUint8(offset),
              data.getUint8(offset + 1),
              data.getUint8(offset + 2),
            );
          }
        });
        return colors;
      }

      final expected = {
        'a1': ChessTheme.squareDark,
        'f1': ChessTheme.squareLight,
        'a8': ChessTheme.squareLight,
        'f8': ChessTheme.squareDark,
      };
      expect(await sample(), expected);

      // White at the bottom: a1 bottom-left, f8 top-right.
      final a1 = board.globalCenterOf(sq('a1'));
      final f8 = board.globalCenterOf(sq('f8'));
      expect(a1.dx < f8.dx && a1.dy > f8.dy, isTrue);

      controller.flip();
      await tester.pump();
      final flippedA1 = board.globalCenterOf(sq('a1'));
      final flippedF8 = board.globalCenterOf(sq('f8'));
      expect(
        flippedA1.dx > flippedF8.dx && flippedA1.dy < flippedF8.dy,
        isTrue,
      );
      expect(await sample(), expected);
    });

    testWidgets('fits the space it is given and keeps a 3:4 board', (
      tester,
    ) async {
      for (final size in const [Size(320, 300), Size(430, 900)]) {
        final (_, board) = await pumpBoard(tester, size: size);
        final board0 = board.geometry.size;
        expect(
          board0.width + 2 * ChessBoard.frameWidth,
          lessThanOrEqualTo(size.width),
        );
        expect(
          board0.height + 2 * ChessBoard.frameWidth,
          lessThanOrEqualTo(size.height),
        );
        expect(board0.width / board0.height, 6 / 8);
      }
    });
  });

  group('input', () {
    testWidgets('tap a piece, then a highlighted square', (tester) async {
      final haptics = recordHaptics(tester);
      final (controller, board) = await pumpBoard(tester);

      await tapSquare(tester, board, 'c2');
      expect(board.selectedSquare, sq('c2'));
      expect(targets(board, TargetKind.move), {'c3', 'c4'});
      expect(haptics, contains('HapticFeedbackType.selectionClick'));

      await tapSquare(tester, board, 'c4');
      expect(controller.current.pieceAt(sq('c4'))?.kind, PieceKind.pawn);
      expect(board.isAnimating, isTrue);
      await tester.pumpAndSettle();
      expect(board.isAnimating, isFalse);
      expect(board.selectedSquare, -1);
      expect(board.scene.lastFrom, sq('c2'));
      expect(board.scene.lastTo, sq('c4'));
    });

    testWidgets('selection is cleared by another tap or a second tap', (
      tester,
    ) async {
      final (_, board) = await pumpBoard(tester);
      await tapSquare(tester, board, 'c2');
      await tapSquare(tester, board, 'e5');
      expect(board.selectedSquare, -1);

      await tapSquare(tester, board, 'c2');
      await tapSquare(tester, board, 'c7'); // an enemy piece out of reach
      expect(board.selectedSquare, -1);

      await tapSquare(tester, board, 'c2');
      await tapSquare(tester, board, 'c2');
      expect(board.selectedSquare, -1);

      await tapSquare(tester, board, 'c2');
      await tapSquare(tester, board, 'd2'); // another own piece
      expect(board.selectedSquare, sq('d2'));
    });

    testWidgets('drag and drop; an illegal drop returns the piece', (
      tester,
    ) async {
      final (controller, board) = await pumpBoard(tester);

      var gesture = await tester.startGesture(board.globalCenterOf(sq('c2')));
      await tester.pump();
      await gesture.moveTo(board.globalCenterOf(sq('c3')));
      await tester.pump();
      expect(board.scene.ghost, sq('c2'));
      expect(board.scene.dragUnits, isNotNull);
      await gesture.moveTo(board.globalCenterOf(sq('c4')));
      await tester.pump();
      expect(board.scene.hover, sq('c4'));
      await gesture.up();
      await tester.pump();
      expect(controller.current.pieceAt(sq('c4'))?.kind, PieceKind.pawn);
      await tester.pumpAndSettle();

      gesture = await tester.startGesture(board.globalCenterOf(sq('d7')));
      await tester.pump();
      await gesture.moveTo(board.globalCenterOf(sq('d4')));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(controller.current.pieceAt(sq('d7'))?.kind, PieceKind.pawn);
      expect(controller.current.pieceAt(sq('d4')), isNull);
      expect(board.selectedSquare, sq('d7'));
      expect(board.isAnimating, isTrue, reason: 'glides back');
      await tester.pumpAndSettle();
      expect(board.scene.ghost, -1);
    });

    testWidgets('no input once the game is over', (tester) async {
      final (controller, board) = await pumpBoard(
        tester,
        fen: '3k2/2ppp1/6/6/6/6/6/R2K2 w - - 0 1',
      );
      await tapSquare(tester, board, 'a1');
      await tapSquare(tester, board, 'a8');
      await tester.pumpAndSettle();
      expect(controller.current.status, GameStatus.checkmate);
      expect(board.scene.checkSquare, sq('d8'));
      await tapSquare(tester, board, 'c7');
      expect(board.selectedSquare, -1);
    });
  });

  group('animation', () {
    testWidgets('castling glides the king and the rook together', (
      tester,
    ) async {
      final (controller, board) = await pumpBoard(
        tester,
        fen: 'r2k1r/pppppp/6/6/6/6/PPPPPP/R2K1R w KQkq - 0 1',
      );
      await tapSquare(tester, board, 'd1');
      expect(targets(board, TargetKind.occupied), {'f1'});
      expect(targets(board, TargetKind.move), {'b1', 'c1', 'e1'});
      await tapSquare(tester, board, 'f1');
      expect(board.scene.glides, hasLength(2));
      await tester.pump(const Duration(milliseconds: 200));
      expect(board.isAnimating, isFalse, reason: 'glides take < 200 ms');
      expect(controller.current.pieceAt(sq('f1'))?.kind, PieceKind.king);
      expect(controller.current.pieceAt(sq('e1'))?.kind, PieceKind.rook);
    });

    testWidgets('a pawn capture glides, forges the knight, then settles', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      final (controller, board) = await pumpBoard(
        tester,
        fen: 'r2k1r/pp1p1p/2p1p1/1P1Q2/6/6/P1PPPP/RB1K1R w KQkq - 0 9',
      );
      await tapSquare(tester, board, 'b5');
      expect(targets(board, TargetKind.occupied), {'c6'});
      await tapSquare(tester, board, 'c6');
      expect(
        controller.current.pieceAt(sq('c6')),
        const Piece(Side.white, PieceKind.knight),
      );
      expect(board.scene.glides, hasLength(1));
      expect(board.scene.fadeSquare, sq('c6'), reason: 'captured pawn fades');

      await tester.pump(const Duration(milliseconds: 200)); // glide done
      expect(board.scene.forgeSquare, sq('c6'));
      expect(board.scene.hidden[sq('c6')], 1);
      expect(haptics, contains('HapticFeedbackType.mediumImpact'));
      expect(haptics, isNot(contains('HapticFeedbackType.heavyImpact')));

      await tester.pump(const Duration(milliseconds: 260));
      expect(haptics, contains('HapticFeedbackType.heavyImpact'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(board.scene.forgeSquare, -1);
      expect(board.isAnimating, isFalse);
      expect(board.scene.hidden[sq('c6')], 0);
      expect(board.scene.checkSquare, sq('d8'), reason: 'the knight checks');
    });

    testWidgets('a new touch interrupts the forge', (tester) async {
      final (controller, board) = await pumpBoard(
        tester,
        fen: 'r2k1r/pp1p1p/2p1p1/1P1Q2/6/6/P1PPPP/RB1K1R w KQkq - 0 9',
      );
      await tapSquare(tester, board, 'b5');
      await tapSquare(tester, board, 'c6');
      await tester.pump(const Duration(milliseconds: 250));
      expect(board.scene.forgeSquare, sq('c6'));

      await tapSquare(tester, board, 'd8'); // Black answers right away
      expect(board.isAnimating, isFalse);
      expect(board.scene.forgeSquare, -1);
      expect(board.selectedSquare, sq('d8'));
      expect(controller.current.sideToMove, Side.black);
    });

    testWidgets('undo glides the move back', (tester) async {
      final (controller, board) = await pumpBoard(tester);
      await tapSquare(tester, board, 'c2');
      await tapSquare(tester, board, 'c4');
      await tester.pumpAndSettle();
      controller.undo();
      await tester.pump();
      expect(board.isAnimating, isTrue);
      expect(board.scene.glides.single.to, sq('c2'));
      await tester.pumpAndSettle();
      expect(board.shownState.pieceAt(sq('c2'))?.kind, PieceKind.pawn);
      expect(board.scene.lastFrom, -1);
    });

    testWidgets('reduced motion: moves and forges apply instantly', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final haptics = recordHaptics(tester);
      final (controller, board) = await pumpBoard(
        tester,
        fen: 'r2k1r/pp1p1p/2p1p1/1P1Q2/6/6/P1PPPP/RB1K1R w KQkq - 0 9',
      );
      await tapSquare(tester, board, 'b5');
      await tapSquare(tester, board, 'c6');
      expect(board.isAnimating, isFalse);
      expect(board.scene.glides, isEmpty);
      expect(board.scene.forgeSquare, -1);
      expect(controller.current.pieceAt(sq('c6'))?.kind, PieceKind.knight);
      expect(haptics, contains('HapticFeedbackType.heavyImpact'));
    });
  });

  group('promotion', () {
    const fen = '3k2/1P4/6/6/6/6/6/3K2 w - - 0 1';

    testWidgets('a quiet back-rank push offers Q/R/B/N', (tester) async {
      final (controller, board) = await pumpBoard(tester, fen: fen);
      await tapSquare(tester, board, 'b7');
      await tapSquare(tester, board, 'b8');
      expect(board.isChoosingPromotion, isTrue);
      for (final kind in ['queen', 'rook', 'bishop', 'knight']) {
        expect(find.bySemanticsLabel('Promote to $kind'), findsOneWidget);
      }
      await tester.tap(find.bySemanticsLabel('Promote to rook'));
      await tester.pumpAndSettle();
      expect(board.isChoosingPromotion, isFalse);
      expect(
        controller.current.pieceAt(sq('b8')),
        const Piece(Side.white, PieceKind.rook),
      );
    });

    testWidgets('tapping outside the picker cancels', (tester) async {
      final (controller, board) = await pumpBoard(tester, fen: fen);
      await tapSquare(tester, board, 'b7');
      await tapSquare(tester, board, 'b8');
      await tester.tapAt(board.globalCenterOf(sq('f2')));
      await tester.pump();
      expect(board.isChoosingPromotion, isFalse);
      expect(board.selectedSquare, -1);
      expect(controller.current.pieceAt(sq('b7'))?.kind, PieceKind.pawn);
    });

    testWidgets('a pawn capture onto the back rank never asks', (tester) async {
      final (controller, board) = await pumpBoard(
        tester,
        fen: 'r2k1r/1P4/6/6/6/6/6/3K2 w kq - 0 1',
      );
      await tapSquare(tester, board, 'b7');
      await tapSquare(tester, board, 'a8');
      expect(board.isChoosingPromotion, isFalse);
      expect(
        controller.current.pieceAt(sq('a8')),
        const Piece(Side.white, PieceKind.knight),
      );
      await tester.pumpAndSettle();
    });
  });
}
