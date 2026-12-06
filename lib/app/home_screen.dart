import 'package:knightout/board/board_painter.dart';
import 'package:knightout/engine/board_state.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder home screen: title plus a static 6x8 board preview.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'KnightOut',
                  style: textTheme.displayMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text('6×8 tactical chess', style: textTheme.titleMedium),
                const SizedBox(height: 32),
                Flexible(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: AspectRatio(
                      aspectRatio: BoardState.files / BoardState.ranks,
                      child: const RepaintBoundary(
                        child: CustomPaint(painter: BoardPainter()),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
