import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:knightout/board/board_geometry.dart';
import 'package:knightout/board/board_layers.dart';
import 'package:knightout/board/board_palette.dart';
import 'package:knightout/board/board_scene.dart';
import 'package:knightout/board/game_controller.dart';
import 'package:knightout/board/kosal_pieces.dart';
import 'package:knightout/board/motion.dart';
import 'package:knightout/board/promotion_picker.dart';
import 'package:knightout/engine/engine.dart';

/// The interactive 6×8 KnightOut board.
///
/// Sizes itself to the largest whole-device-pixel square cells that fit,
/// inside a thin frame. Input: tap a piece then a destination, or drag it
/// (the origin keeps a faint ghost). Every state change of [controller] is
/// animated: spring glides (castling rook included), the Pawn → Knight
/// forge, and instant updates when `MediaQuery.disableAnimations` is set.
class ChessBoard extends StatefulWidget {
  const ChessBoard({
    super.key,
    required this.controller,
    required this.palette,
    this.pieceSet,
  });

  final GameController controller;
  final BoardPalette palette;

  /// The Kosal pieces; the board draws empty squares until they are loaded.
  final PieceSet? pieceSet;

  /// Width of the frame around the squares, in logical pixels.
  static const double frameWidth = 2;

  @override
  State<ChessBoard> createState() => ChessBoardState();
}

/// Exposed for tests (`tester.state<ChessBoardState>(...)`).
class ChessBoardState extends State<ChessBoard> with TickerProviderStateMixin {
  final BoardScene _scene = BoardScene();
  final _Repaint _markers = _Repaint();
  final _Repaint _pieces = _Repaint();
  final _Repaint _motion = _Repaint();
  final ValueNotifier<Offset> _shake = ValueNotifier(Offset.zero);

  late final AnimationController _glide = AnimationController(vsync: this)
    ..addStatusListener(_onGlideStatus);
  late final AnimationController _forge =
      AnimationController(vsync: this, duration: ForgeTimeline.duration)
        ..addListener(_onForgeTick)
        ..addStatusListener(_onForgeStatus);
  late final Listenable _motionRepaint = Listenable.merge([
    _glide,
    _forge,
    _motion,
  ]);

  late GameState _shown;
  bool _animate = true;
  bool _forgePending = false;
  bool _impactFired = false;

  // Pointer tracking (one finger at a time).
  int? _pointer;
  Offset _downAt = Offset.zero;
  bool _dragging = false;
  bool _deselectOnUp = false;

  /// Board position (cell units) a dragged piece was dropped at; the next
  /// move glides from there.
  Offset? _pendingDrop;
  _Promotion? _promotion;

  CoordinateLabels? _labels;
  PieceSet? _rasterizedFrom;
  final GlobalKey _squaresKey = GlobalKey();

  /// The state currently drawn.
  GameState get shownState => _shown;

  /// Selected square, or -1.
  int get selectedSquare => _scene.selected;

  /// Whether a glide or the forge is running.
  bool get isAnimating => _glide.isAnimating || _forge.isAnimating;

  /// Whether the promotion picker is open.
  bool get isChoosingPromotion => _promotion != null;

  /// Board geometry of the last layout.
  BoardGeometry get geometry => _scene.geometry;

  /// What the layers draw.
  @visibleForTesting
  BoardScene get scene => _scene;

  /// Global position of the centre of [square] (for tests and tooling).
  @visibleForTesting
  Offset globalCenterOf(int square) {
    final box = _squaresKey.currentContext!.findRenderObject()! as RenderBox;
    return box.localToGlobal(_scene.geometry.centerOf(square));
  }

  @override
  void initState() {
    super.initState();
    _attach(widget.controller);
    _syncPosition(_shown);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animate = !MediaQuery.disableAnimationsOf(context);
    if (!_animate) _finishAnimations();
  }

  @override
  void didUpdateWidget(ChessBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller);
      _attach(widget.controller);
      _finishAnimations();
      _resetInteraction(rebuild: false);
      _syncPosition(_shown);
    }
  }

  @override
  void dispose() {
    _detach(widget.controller);
    _glide.dispose();
    _forge.dispose();
    _shake.dispose();
    _markers.dispose();
    _pieces.dispose();
    _motion.dispose();
    _labels?.dispose();
    _scene.images?.dispose();
    super.dispose();
  }

  void _attach(GameController controller) {
    _shown = controller.current;
    controller.state.addListener(_onStateChanged);
    controller.flipped.addListener(_onFlipped);
  }

  void _detach(GameController controller) {
    controller.state.removeListener(_onStateChanged);
    controller.flipped.removeListener(_onFlipped);
  }

  // ---------------------------------------------------------------- layout

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.devicePixelRatioOf(context);
        final frame = math.max(1, (ChessBoard.frameWidth * dpr).round()) / dpr;
        final fit = math.min(
          (constraints.maxWidth - 2 * frame) / Square.files,
          (constraints.maxHeight - 2 * frame) / Square.ranks,
        );
        final cell = (fit * dpr).floorToDouble() / dpr;
        if (!cell.isFinite || cell <= 0) return const SizedBox.shrink();
        _layout(cell, dpr);
        return Center(child: _buildBoard(frame));
      },
    );
  }

  void _layout(double cell, double dpr) {
    final geometry = BoardGeometry(
      cell: cell,
      flipped: widget.controller.flipped.value,
    );
    _scene
      ..geometry = geometry
      ..devicePixelRatio = dpr;

    final fontSize = (cell * 0.17).clamp(8.0, 12.0);
    final baseStyle = DefaultTextStyle.of(context).style;
    final labels = _labels;
    if (labels == null ||
        labels.fontSize != fontSize ||
        labels.palette != widget.palette ||
        labels.baseStyle.fontFamily != baseStyle.fontFamily) {
      labels?.dispose();
      _labels = CoordinateLabels(
        fontSize: fontSize,
        palette: widget.palette,
        baseStyle: TextStyle(
          fontFamily: baseStyle.fontFamily,
          fontFamilyFallback: baseStyle.fontFamilyFallback,
        ),
      );
    }

    final set = widget.pieceSet;
    final pixels = (cell * pieceScale * dpr).round();
    final images = _scene.images;
    if (set != null &&
        (images == null || images.pixels != pixels || _rasterizedFrom != set)) {
      images?.dispose();
      _scene.images = set.rasterize(pixels);
      _rasterizedFrom = set;
    }
  }

  Widget _buildBoard(double frame) {
    final geometry = _scene.geometry;
    final images = _scene.images;
    final palette = widget.palette;
    final promotion = _promotion;
    final pieceSet = widget.pieceSet;

    Widget board = SizedBox.fromSize(
      key: _squaresKey,
      size: geometry.size,
      child: Stack(
        children: [
          RepaintBoundary(
            child: CustomPaint(
              size: geometry.size,
              isComplex: true,
              painter: SquaresPainter(
                geometry: geometry,
                palette: palette,
                labels: _labels!,
              ),
            ),
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: MarkersPainter(
                  scene: _scene,
                  geometry: geometry,
                  palette: palette,
                  repaint: _markers,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: PiecesPainter(
                  scene: _scene,
                  geometry: geometry,
                  images: images,
                  palette: palette,
                  repaint: _pieces,
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: MotionPainter(
                  scene: _scene,
                  geometry: geometry,
                  images: images,
                  palette: palette,
                  glide: _glide,
                  repaint: _motionRepaint,
                ),
              ),
            ),
          ),
          if (promotion != null && pieceSet != null)
            Positioned.fill(
              child: PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, _) {
                  if (!didPop) cancelPromotion();
                },
                child: PromotionPicker(
                  geometry: geometry,
                  square: promotion.to,
                  side: _shown.sideToMove,
                  pieceSet: pieceSet,
                  palette: palette,
                  onSelected: choosePromotion,
                  onCancel: cancelPromotion,
                ),
              ),
            ),
        ],
      ),
    );

    board = Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerUp,
      onPointerCancel: _onPointerCancel,
      child: board,
    );

    return ValueListenableBuilder<Offset>(
      valueListenable: _shake,
      builder: (context, offset, child) =>
          Transform.translate(offset: offset, child: child),
      child: DecoratedBox(
        decoration: BoxDecoration(color: palette.frame),
        child: Padding(padding: EdgeInsets.all(frame), child: board),
      ),
    );
  }

  // ----------------------------------------------------------------- input

  void _onPointerDown(PointerDownEvent event) {
    if (_pointer != null || _promotion != null) return;
    _finishAnimations();
    final state = _shown;
    if (state.isGameOver) return;
    final square = _scene.geometry.squareAt(event.localPosition);
    if (square < 0) return;

    final selected = _scene.selected;
    if (selected >= 0 && _scene.targets[square] != TargetKind.none) {
      _tryMove(selected, square);
      return;
    }
    final piece = state.pieceAt(square);
    if (piece == null || piece.side != state.sideToMove) {
      _deselect();
      return;
    }

    _deselectOnUp = square == selected;
    if (!_deselectOnUp) _select(square);
    HapticFeedback.selectionClick();
    _pointer = event.pointer;
    _downAt = event.localPosition;
    _dragging = false;
    final touch = event.kind == PointerDeviceKind.touch;
    _scene
      ..liftSquare = square
      ..dragUnits = null
      ..dragScale = touch ? BoardMotion.dragScaleTouch : 1
      ..dragLift = touch ? BoardMotion.dragLiftTouch : 0;
    _scene.hidden[square] = 1;
    _pieces.notify();
    _motion.notify();
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _pointer || _scene.liftSquare < 0) return;
    if (!_dragging) {
      if ((event.localPosition - _downAt).distance < BoardMotion.dragSlop) {
        return;
      }
      _dragging = true;
      _deselectOnUp = false;
      _scene.ghost = _scene.liftSquare;
      _scene.hidden[_scene.liftSquare] = 0;
      _pieces.notify();
    }
    _scene.dragUnits = _scene.geometry.toUnits(event.localPosition);
    final under = _scene.geometry.squareAt(event.localPosition);
    final hover =
        under >= 0 &&
            under != _scene.liftSquare &&
            _scene.targets[under] != TargetKind.none
        ? under
        : -1;
    if (hover != _scene.hover) {
      _scene.hover = hover;
      _markers.notify();
    }
    _motion.notify();
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    final from = _scene.liftSquare;
    if (!_dragging) {
      _dropLift();
      if (_deselectOnUp) _deselect();
      return;
    }
    final to = _scene.geometry.squareAt(event.localPosition);
    final dropped = _draggedPieceUnits();
    _dropLift();
    if (to >= 0 && to != from && _scene.targets[to] != TargetKind.none) {
      _tryMove(from, to, dropped: dropped);
    } else {
      _returnPiece(from, dropped);
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    final from = _scene.liftSquare;
    final dropped = _dragging ? _draggedPieceUnits() : null;
    _dropLift();
    if (dropped != null) _returnPiece(from, dropped);
  }

  /// Centre of the dragged piece as drawn (it floats above a finger).
  Offset _draggedPieceUnits() =>
      (_scene.dragUnits ?? _scene.geometry.centerUnits(_scene.liftSquare)) -
      Offset(0, _scene.dragLift);

  /// Puts a held or dragged piece back down (without moving it).
  void _dropLift() {
    if (_scene.liftSquare >= 0) _scene.hidden[_scene.liftSquare] = 0;
    _dragging = false;
    _scene
      ..liftSquare = -1
      ..dragUnits = null
      ..ghost = -1
      ..hover = -1;
    _markers.notify();
    _pieces.notify();
    _motion.notify();
  }

  /// Glides a dropped piece back to its square; the selection stays.
  void _returnPiece(int square, Offset from) {
    if (!_animate || square < 0 || _scene.position[square] == 0) return;
    _scene.glides.add(Glide(_scene.position[square], from, square));
    _scene.hidden[square] = 1;
    _pieces.notify();
    _glide.animateWith(BoardMotion.glide());
  }

  void _select(int square) {
    _scene
      ..selected = square
      ..targets.fillRange(0, Square.count, TargetKind.none);
    for (final move in _shown.legalMovesFrom(square)) {
      _scene.targets[move.to] = _shown.codeAt(move.to) == 0
          ? TargetKind.move
          : TargetKind.occupied;
    }
    _markers.notify();
  }

  void _deselect() {
    if (_scene.selected < 0) return;
    _scene
      ..selected = -1
      ..targets.fillRange(0, Square.count, TargetKind.none);
    _markers.notify();
  }

  /// Plays from → to, asking for the promotion piece when there is a choice.
  void _tryMove(int from, int to, {Offset? dropped}) {
    final moves = [
      for (final move in _shown.legalMovesFrom(from))
        if (move.to == to) move,
    ];
    if (moves.isEmpty) return;
    if (moves.length > 1) {
      setState(() => _promotion = _Promotion(from, to));
      return;
    }
    _pendingDrop = dropped;
    widget.controller.play(moves.single);
  }

  /// Completes a pending promotion with [kind].
  void choosePromotion(PieceKind kind) {
    final promotion = _promotion;
    if (promotion == null) return;
    setState(() => _promotion = null);
    widget.controller.play(Move(promotion.from, promotion.to, promotion: kind));
  }

  /// Closes the promotion picker without moving.
  void cancelPromotion() {
    if (_promotion == null) return;
    setState(() => _promotion = null);
    _deselect();
  }

  // ------------------------------------------------------------ transitions

  void _onFlipped() {
    _finishAnimations();
    _resetInteraction();
    setState(() {});
  }

  void _onStateChanged() {
    final next = widget.controller.current;
    final previous = _shown;
    final dropped = _pendingDrop;
    _pendingDrop = null;
    _shown = next;

    _finishAnimations();
    _resetInteraction();
    _syncPosition(next);

    final forward = identical(next.previous, previous) && next.lastMove != null;
    final backward =
        identical(previous.previous, next) && previous.lastMove != null;
    if (_animate) {
      if (forward) {
        _animateMove(previous, next, next.lastMove!, dropped);
      } else if (backward) {
        _animateUndo(previous, next, previous.lastMove!);
      }
    } else if (forward && next.lastMove!.isKnightForge) {
      HapticFeedback.heavyImpact();
    }
    _markers.notify();
    _pieces.notify();
    _motion.notify();
  }

  void _syncPosition(GameState state) {
    _scene.position.setAll(0, state.board);
    final last = state.lastMove;
    _scene
      ..lastFrom = last?.from ?? -1
      ..lastTo = last?.to ?? -1
      ..checkSquare = state.isCheck ? state.kingSquare(state.sideToMove) : -1;
  }

  void _animateMove(
    GameState before,
    GameState after,
    Move move,
    Offset? from,
  ) {
    final geometry = _scene.geometry;
    final moving = before.codeAt(move.from);
    _scene.glides.add(
      Glide(moving, from ?? geometry.centerUnits(move.from), move.to),
    );
    _scene.hidden[move.to] = 1;
    final captured = before.codeAt(move.to);
    if (captured != 0 && !move.isCastling) {
      _scene
        ..fadeCode = captured
        ..fadeSquare = move.to;
    }
    if (move.isCastling) {
      final (rookFrom, rookTo) = Rules.castlingRookSquares(
        before.sideToMove,
        kingside: move.isKingsideCastle,
      );
      _scene.glides.add(
        Glide(before.codeAt(rookFrom), geometry.centerUnits(rookFrom), rookTo),
      );
      _scene.hidden[rookTo] = 1;
    }
    if (move.isKnightForge) {
      _forgePending = true;
      _scene
        ..forgeSquare = move.to
        ..forgePawn = moving
        ..forgeKnight = after.codeAt(move.to);
      ForgeTimeline.evaluate(0, _scene.forgeFrame);
    }
    _glide.animateWith(BoardMotion.glide());
  }

  void _animateUndo(GameState before, GameState after, Move move) {
    final geometry = _scene.geometry;
    _scene.glides.add(
      Glide(after.codeAt(move.from), geometry.centerUnits(move.to), move.from),
    );
    _scene.hidden[move.from] = 1;
    if (move.isCastling) {
      final (rookFrom, rookTo) = Rules.castlingRookSquares(
        after.sideToMove,
        kingside: move.isKingsideCastle,
      );
      _scene.glides.add(
        Glide(after.codeAt(rookFrom), geometry.centerUnits(rookTo), rookFrom),
      );
      _scene.hidden[rookFrom] = 1;
    }
    _glide.animateWith(BoardMotion.glide());
  }

  void _onGlideStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final forge = _forgePending;
    _forgePending = false;
    _scene
      ..glides.clear()
      ..fadeCode = 0
      ..fadeSquare = -1;
    _scene.hidden.fillRange(0, Square.count, 0);
    if (forge && _scene.forgeSquare >= 0) {
      _scene.hidden[_scene.forgeSquare] = 1;
      _impactFired = false;
      HapticFeedback.mediumImpact();
      _forge.forward(from: 0);
    }
    _pieces.notify();
    _motion.notify();
  }

  void _onForgeTick() {
    final ms = _forge.value * ForgeTimeline.totalMs;
    ForgeTimeline.evaluate(ms, _scene.forgeFrame);
    _shake.value = _scene.forgeFrame.shake;
    if (!_impactFired && ms >= ForgeTimeline.impactMs) {
      _impactFired = true;
      HapticFeedback.heavyImpact();
    }
  }

  void _onForgeStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _scene.forgeSquare = -1;
    _scene.hidden.fillRange(0, Square.count, 0);
    _shake.value = Offset.zero;
    _pieces.notify();
    _motion.notify();
  }

  /// Jumps every running animation to its end (they are interruptible).
  void _finishAnimations() {
    if (_glide.isAnimating) _glide.stop();
    if (_forge.isAnimating) _forge.stop();
    _forgePending = false;
    _scene.clearMotion();
    _shake.value = Offset.zero;
    _pieces.notify();
    _motion.notify();
  }

  void _resetInteraction({bool rebuild = true}) {
    _pointer = null;
    _dragging = false;
    _deselectOnUp = false;
    _scene.clearInteraction();
    if (_promotion != null) {
      if (rebuild) {
        setState(() => _promotion = null);
      } else {
        _promotion = null;
      }
    }
    _markers.notify();
  }
}

final class _Promotion {
  const _Promotion(this.from, this.to);

  final int from;
  final int to;
}

/// A repaint trigger for one layer.
final class _Repaint extends ChangeNotifier {
  void notify() => notifyListeners();
}
