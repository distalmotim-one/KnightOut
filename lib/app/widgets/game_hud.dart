import 'package:knightout/app/theme/chess_theme.dart';
import 'package:knightout/board/game_controller.dart';
import 'package:knightout/engine/engine.dart';
import 'package:material_ui/material_ui.dart';

/// Whose turn it is (with check and the last move), or the result banner
/// once the game is over. Rebuilds only when the game state changes.
class GameStatusBar extends StatelessWidget {
  const GameStatusBar({
    super.key,
    required this.controller,
    required this.onNewGame,
  });

  final GameController controller;
  final VoidCallback onNewGame;

  /// Minimum height of both variants, so the board does not jump (it can
  /// grow with large accessibility text).
  static const double height = 56;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: height),
        child: Center(
          child: ValueListenableBuilder<GameState>(
            valueListenable: controller.state,
            builder: (context, state, _) => state.isGameOver
                ? ResultBanner(state: state, onNewGame: onNewGame)
                : TurnIndicator(state: state),
          ),
        ),
      ),
    );
  }
}

/// "White to move", a crimson "Check" badge and the last move in SAN.
class TurnIndicator extends StatelessWidget {
  const TurnIndicator({super.key, required this.state});

  final GameState state;

  static String sideName(Side side) => side == Side.white ? 'White' : 'Black';

  /// The move that led to [state], numbered: `12. cxd5=N` / `12… Kd7`.
  static String? lastMoveText(GameState state) {
    final before = state.previous;
    final move = state.lastMove;
    if (before == null || move == null) return null;
    final san = Notation.san(before, move, state);
    final number = before.fullmoveNumber;
    return before.sideToMove == Side.white ? '$number. $san' : '$number… $san';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final side = state.sideToMove;
    final lastMove = lastMoveText(state);
    return Row(
      children: [
        _TurnDisc(side: side),
        const SizedBox(width: 10),
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  '${sideName(side)} to move',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium,
                ),
              ),
              if (state.isCheck) ...[
                const SizedBox(width: 8),
                const CheckBadge(),
              ],
            ],
          ),
        ),
        if (lastMove != null) ...[
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 128),
            child: Text(
              lastMove,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: textTheme.bodyMedium?.copyWith(
                color: ChessTheme.textMuted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A disc in the colour of the side to move.
class _TurnDisc extends StatelessWidget {
  const _TurnDisc({required this.side});

  final Side side;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      excludeSemantics: true,
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: side == Side.white
              ? ChessTheme.pieceWhiteRef
              : ChessTheme.pieceBlackRef,
          border: Border.all(color: ChessTheme.squareLight, width: 1.5),
        ),
      ),
    );
  }
}

/// Crimson "Check" badge.
class CheckBadge extends StatelessWidget {
  const CheckBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: ChessTheme.check,
        borderRadius: BorderRadius.all(Radius.circular(999)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          'Check',
          maxLines: 1,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: ChessTheme.markerLight,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// Result of a finished game, with a shortcut to a new one.
class ResultBanner extends StatelessWidget {
  const ResultBanner({super.key, required this.state, required this.onNewGame});

  final GameState state;
  final VoidCallback onNewGame;

  static (String, String) describe(GameState state) => switch (state.status) {
    GameStatus.checkmate => (
      'Checkmate',
      '${TurnIndicator.sideName(state.winner!)} wins',
    ),
    GameStatus.stalemate => ('Stalemate', 'Draw'),
    GameStatus.drawByInsufficientMaterial => ('Draw', 'Insufficient material'),
    GameStatus.drawByFiftyMoveRule => ('Draw', 'Fifty-move rule'),
    GameStatus.drawByThreefoldRepetition => ('Draw', 'Threefold repetition'),
    GameStatus.inProgress => ('', ''),
  };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (title, detail) = describe(state);
    final decisive = state.status == GameStatus.checkmate;
    return Semantics(
      liveRegion: true,
      container: true,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: ChessTheme.frame,
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
          child: Row(
            children: [
              Icon(
                decisive ? Icons.emoji_events_rounded : Icons.handshake_rounded,
                color: ChessTheme.squareLight,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium?.copyWith(
                        color: ChessTheme.squareLight,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: ChessTheme.text,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(onPressed: onNewGame, child: const Text('New game')),
            ],
          ),
        ),
      ),
    );
  }
}

/// Undo / Flip / New game.
class GameControls extends StatelessWidget {
  const GameControls({
    super.key,
    required this.controller,
    required this.onNewGame,
  });

  final GameController controller;
  final VoidCallback onNewGame;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        children: [
          Expanded(
            child: ValueListenableBuilder<GameState>(
              valueListenable: controller.state,
              builder: (context, state, _) => _ControlButton(
                icon: Icons.undo_rounded,
                label: 'Undo',
                onPressed: state.canUndo ? controller.undo : null,
              ),
            ),
          ),
          Expanded(
            child: _ControlButton(
              icon: Icons.swap_vert_rounded,
              label: 'Flip',
              onPressed: controller.flip,
            ),
          ),
          Expanded(
            child: _ControlButton(
              icon: Icons.restart_alt_rounded,
              label: 'New game',
              onPressed: onNewGame,
            ),
          ),
        ],
      ),
    );
  }
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 22),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}
