import 'package:flutter_svg/flutter_svg.dart';
import 'package:knightout/app/brand.dart';
import 'package:knightout/app/theme/chess_theme.dart';
import 'package:knightout/app/widgets/game_hud.dart';
import 'package:knightout/board/chess_board.dart';
import 'package:knightout/board/game_controller.dart';
import 'package:knightout/board/kosal_pieces.dart';
import 'package:knightout/engine/engine.dart';
import 'package:material_ui/material_ui.dart';

/// Pass-and-play: the wordmark bar, the board, the turn/result line and the
/// Undo / Flip / New game controls. Fits widths from 320 to 430 lp.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, this.initialState});

  /// Starting position (defaults to the KnightOut set-up).
  final GameState? initialState;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final GameController _controller = GameController(widget.initialState);

  /// Usually preloaded by the splash, so the first frame already has pieces.
  PieceSet? _pieces = PieceSet.cached();

  @override
  void initState() {
    super.initState();
    if (_pieces == null) {
      PieceSet.load().then((pieces) {
        if (mounted) setState(() => _pieces = pieces);
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _newGame() {
    final abandoned = _controller.newGame();
    if (!abandoned.canUndo || abandoned.isGameOver) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('New game started'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => _controller.restore(abandoned),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion(
      value: ChessTheme.systemUi,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const _TopBar(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: ChessBoard(
                    controller: _controller,
                    palette: ChessTheme.boardPalette,
                    pieceSet: _pieces,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              GameStatusBar(controller: _controller, onNewGame: _newGame),
              GameControls(controller: _controller, onNewGame: _newGame),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  static const double _wordmarkHeight = 20;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Row(
        children: [
          SvgPicture.asset(
            Brand.wordmarkGold,
            height: _wordmarkHeight,
            width: _wordmarkHeight * Brand.wordmarkAspectRatio,
            semanticsLabel: Brand.name,
          ),
          const Spacer(),
          Flexible(
            child: Text(
              'Pass & play',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: ChessTheme.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
