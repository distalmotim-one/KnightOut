import 'dart:math' as math;

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';
import 'package:knightout/board/board_geometry.dart';
import 'package:knightout/board/board_palette.dart';
import 'package:knightout/board/board_scene.dart';
import 'package:knightout/board/kosal_pieces.dart';
import 'package:knightout/board/motion.dart';
import 'package:knightout/engine/engine.dart';

/// Rank numbers (left edge) and file letters (bottom edge), laid out once
/// per font size so painting allocates nothing.
final class CoordinateLabels {
  CoordinateLabels({
    required this.fontSize,
    required this.palette,
    this.baseStyle = const TextStyle(),
  }) : _files = _build(
         Square.fileLetters.split(''),
         fontSize,
         palette,
         baseStyle,
       ),
       _ranks = _build(
         [for (var rank = 1; rank <= Square.ranks; rank++) '$rank'],
         fontSize,
         palette,
         baseStyle,
       );

  final double fontSize;
  final BoardPalette palette;

  /// Ambient text style (font family); size, weight and colour are set here.
  final TextStyle baseStyle;

  /// [label index * 2 + (dark ? 1 : 0)].
  final List<TextPainter> _files;
  final List<TextPainter> _ranks;

  static List<TextPainter> _build(
    List<String> labels,
    double fontSize,
    BoardPalette palette,
    TextStyle baseStyle,
  ) => [
    for (final label in labels)
      for (final dark in const [false, true])
        TextPainter(
          text: TextSpan(
            text: label,
            style: baseStyle.copyWith(
              color: palette.coordinate(dark: dark),
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              height: 1,
              letterSpacing: 0,
              decoration: TextDecoration.none,
            ),
          ),
          textDirection: TextDirection.ltr,
          textScaler: TextScaler.noScaling,
        )..layout(),
  ];

  void paint(Canvas canvas, BoardGeometry geometry) {
    final cell = geometry.cell;
    final inset = math.max(2.0, cell * 0.05);
    for (var column = 0; column < Square.files; column++) {
      final square = geometry.squareAtCell(column, Square.ranks - 1);
      final label =
          _files[Square.fileOf(square) * 2 + (Square.isDark(square) ? 1 : 0)];
      label.paint(
        canvas,
        Offset(
          (column + 1) * cell - inset - label.width,
          Square.ranks * cell - inset - label.height,
        ),
      );
    }
    for (var row = 0; row < Square.ranks; row++) {
      final square = geometry.squareAtCell(0, row);
      final label =
          _ranks[Square.rankOf(square) * 2 + (Square.isDark(square) ? 1 : 0)];
      label.paint(canvas, Offset(inset, row * cell + inset));
    }
  }

  void dispose() {
    for (final label in [..._files, ..._ranks]) {
      label.dispose();
    }
  }
}

/// Layer 1: flat matte squares and coordinates. Repaints only on resize,
/// flip or a palette change.
class SquaresPainter extends CustomPainter {
  SquaresPainter({
    required this.geometry,
    required this.palette,
    required this.labels,
  }) : _light = Paint()..color = palette.squareLight,
       _dark = Paint()..color = palette.squareDark;

  final BoardGeometry geometry;
  final BoardPalette palette;
  final CoordinateLabels labels;
  final Paint _light;
  final Paint _dark;

  @override
  void paint(Canvas canvas, Size size) {
    // Champagne underneath, sapphire on top: no seams between squares.
    canvas.drawRect(Offset.zero & geometry.size, _light);
    for (var square = 0; square < Square.count; square++) {
      if (Square.isDark(square)) {
        canvas.drawRect(geometry.rectOf(square), _dark);
      }
    }
    labels.paint(canvas, geometry);
  }

  @override
  bool shouldRepaint(SquaresPainter oldDelegate) =>
      oldDelegate.geometry != geometry ||
      oldDelegate.palette != palette ||
      oldDelegate.labels != labels;
}

/// Layer 2: last move, check, selection, drag target and legal moves.
class MarkersPainter extends CustomPainter {
  MarkersPainter({
    required this.scene,
    required this.geometry,
    required this.palette,
    required super.repaint,
  });

  final BoardScene scene;
  final BoardGeometry geometry;
  final BoardPalette palette;

  final Paint _fill = Paint();
  final Paint _stroke = Paint()..style = PaintingStyle.stroke;
  final Path _path = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final cell = geometry.cell;
    if (cell <= 0) return;
    if (scene.lastFrom >= 0) _lastMove(canvas, scene.lastFrom);
    if (scene.lastTo >= 0) _lastMove(canvas, scene.lastTo);
    if (scene.checkSquare >= 0) _checkRing(canvas, scene.checkSquare);
    if (scene.hover >= 0) _hover(canvas, scene.hover);
    if (scene.selected >= 0) _selection(canvas, scene.selected);
    for (var square = 0; square < Square.count; square++) {
      switch (scene.targets[square]) {
        case TargetKind.move:
          _dot(canvas, square);
        case TargetKind.occupied:
          _ring(canvas, square);
      }
    }
  }

  /// Paired corner brackets (top-left and bottom-right), quieter than the
  /// selection border.
  void _lastMove(Canvas canvas, int square) {
    final rect = geometry.rectOf(square);
    final cell = geometry.cell;
    final width = math.max(2.0, cell * 0.055);
    final inset = width / 2 + cell * 0.04;
    final arm = cell * 0.24;
    final r = rect.deflate(inset);
    _path
      ..reset()
      ..moveTo(r.left, r.top + arm)
      ..lineTo(r.left, r.top)
      ..lineTo(r.left + arm, r.top)
      ..moveTo(r.right - arm, r.bottom)
      ..lineTo(r.right, r.bottom)
      ..lineTo(r.right, r.bottom - arm);
    _stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter
      ..color = palette
          .marker(dark: Square.isDark(square))
          .withValues(alpha: 0.8);
    canvas.drawPath(_path, _stroke);
  }

  /// Full inset border around the selected piece.
  void _selection(Canvas canvas, int square) {
    final cell = geometry.cell;
    final width = math.max(2.5, cell * 0.075);
    _stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.miter
      ..color = palette.marker(dark: Square.isDark(square));
    canvas.drawRect(geometry.rectOf(square).deflate(width / 2), _stroke);
  }

  /// Soft disc under a dragged piece's legal destination. It is wider than
  /// a square, so it is clipped (hard edge, no anti-aliasing) to the board.
  void _hover(Canvas canvas, int square) {
    _fill.color = palette.markerDark.withValues(alpha: 0.2);
    canvas
      ..save()
      ..clipRect(Offset.zero & geometry.size, doAntiAlias: false)
      ..drawCircle(geometry.centerOf(square), geometry.cell * 0.72, _fill)
      ..restore();
  }

  /// Legal empty square: dot of 22 % of the square with a contrasting edge.
  void _dot(Canvas canvas, int square) {
    final cell = geometry.cell;
    final center = geometry.centerOf(square);
    final radius = cell * 0.11;
    _fill.color = palette.markerDark.withValues(alpha: 0.55);
    canvas.drawCircle(center, radius, _fill);
    _stroke
      ..strokeWidth = math.max(1.25, cell * 0.028)
      ..color = palette.marker(dark: Square.isDark(square));
    canvas.drawCircle(center, radius, _stroke);
  }

  /// Legal capture: inset ring with the same contrasting edge.
  void _ring(Canvas canvas, int square) {
    final cell = geometry.cell;
    final center = geometry.centerOf(square);
    final body = cell * 0.07;
    final edge = math.max(1.25, cell * 0.028);
    final outer = cell / 2 - cell * 0.035;
    _stroke
      ..strokeWidth = body
      ..color = palette.markerDark.withValues(alpha: 0.5);
    canvas.drawCircle(center, outer - edge - body / 2, _stroke);
    _stroke
      ..strokeWidth = edge
      ..color = palette.marker(dark: Square.isDark(square));
    canvas.drawCircle(center, outer - edge / 2, _stroke);
  }

  /// Crimson ring behind the king in check (its badge is on the pieces layer).
  void _checkRing(Canvas canvas, int square) {
    final cell = geometry.cell;
    final width = math.max(2.5, cell * 0.08);
    _stroke
      ..strokeWidth = width
      ..color = palette.check;
    canvas.drawCircle(
      geometry.centerOf(square),
      cell / 2 - width / 2 - cell * 0.02,
      _stroke,
    );
  }

  @override
  bool shouldRepaint(MarkersPainter oldDelegate) =>
      oldDelegate.scene != scene ||
      oldDelegate.geometry != geometry ||
      oldDelegate.palette != palette;
}

/// Layer 3: the pieces at rest, plus the check badge above them.
class PiecesPainter extends CustomPainter {
  PiecesPainter({
    required this.scene,
    required this.geometry,
    required this.images,
    required this.palette,
    required super.repaint,
  });

  final BoardScene scene;
  final BoardGeometry geometry;
  final PieceImages? images;
  final BoardPalette palette;

  final Paint _piece = Paint()..filterQuality = FilterQuality.low;
  // Only the alpha of a paint's colour affects an image.
  late final Paint _ghost = Paint()
    ..filterQuality = FilterQuality.low
    ..color = palette.markerLight.withValues(alpha: BoardMotion.ghostOpacity);
  final Paint _badge = Paint();
  final Paint _badgeStroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final images = this.images;
    if (images != null) {
      final extent = scene.pieceExtent;
      final dpr = scene.devicePixelRatio;
      for (var square = 0; square < Square.count; square++) {
        final code = scene.position[square];
        if (code == 0 || scene.hidden[square] != 0) continue;
        final center = geometry.centerOf(square);
        // Snap to device pixels so the 1:1 raster stays crisp.
        final left = ((center.dx - extent / 2) * dpr).roundToDouble() / dpr;
        final top = ((center.dy - extent / 2) * dpr).roundToDouble() / dpr;
        images.draw(
          canvas,
          code,
          Rect.fromLTWH(left, top, extent, extent),
          square == scene.ghost ? _ghost : _piece,
        );
      }
    }
    if (scene.checkSquare >= 0) _checkBadge(canvas, scene.checkSquare);
  }

  void _checkBadge(Canvas canvas, int square) {
    final cell = geometry.cell;
    final rect = geometry.rectOf(square);
    final radius = cell * 0.13;
    final center = Offset(
      rect.right - radius - cell * 0.04,
      rect.top + radius + cell * 0.04,
    );
    _badge.color = palette.check;
    canvas.drawCircle(center, radius, _badge);
    _badgeStroke
      ..strokeWidth = math.max(1.25, cell * 0.025)
      ..color = palette.markerLight;
    canvas.drawCircle(center, radius, _badgeStroke);
    // A "+" (check) glyph drawn as two strokes.
    final arm = radius * 0.48;
    _badgeStroke.strokeWidth = math.max(1.5, cell * 0.035);
    canvas
      ..drawLine(
        center.translate(-arm, 0),
        center.translate(arm, 0),
        _badgeStroke,
      )
      ..drawLine(
        center.translate(0, -arm),
        center.translate(0, arm),
        _badgeStroke,
      );
  }

  @override
  bool shouldRepaint(PiecesPainter oldDelegate) =>
      oldDelegate.scene != scene ||
      oldDelegate.geometry != geometry ||
      oldDelegate.images != images ||
      oldDelegate.palette != palette;
}

/// Layer 4: everything that moves — glides, the forge, the lifted or
/// dragged piece. Repaints every frame only while something moves.
class MotionPainter extends CustomPainter {
  MotionPainter({
    required this.scene,
    required this.geometry,
    required this.images,
    required this.palette,
    required this.glide,
    required super.repaint,
  });

  final BoardScene scene;
  final BoardGeometry geometry;
  final PieceImages? images;
  final BoardPalette palette;

  /// Progress 0 → 1 of the running glides.
  final Animation<double> glide;

  final Paint _piece = Paint()..filterQuality = FilterQuality.medium;
  final Paint _fill = Paint();
  final Paint _ring = Paint()..style = PaintingStyle.stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final images = this.images;
    if (images == null || geometry.cell <= 0) return;
    final cell = geometry.cell;
    final extent = scene.pieceExtent;

    if (scene.glides.isNotEmpty) {
      final t = glide.value;
      if (scene.fadeSquare >= 0 && t < 1) {
        _drawPiece(
          canvas,
          images,
          scene.fadeCode,
          geometry.centerOf(scene.fadeSquare),
          extent,
          1 - t,
        );
      }
      for (final item in scene.glides) {
        final from = item.from * cell;
        final to = geometry.centerOf(item.to);
        _drawPiece(
          canvas,
          images,
          item.code,
          Offset.lerp(from, to, t)!,
          extent,
        );
      }
    }

    if (scene.forgeSquare >= 0 && scene.glides.isEmpty) {
      _forge(canvas, images, cell, extent);
    }

    final lift = scene.liftSquare;
    if (lift >= 0 && scene.position[lift] != 0) {
      final drag = scene.dragUnits;
      if (drag == null) {
        _drawPiece(
          canvas,
          images,
          scene.position[lift],
          geometry.centerOf(lift),
          extent * BoardMotion.liftScale,
        );
      } else {
        _drawPiece(
          canvas,
          images,
          scene.position[lift],
          (drag - Offset(0, scene.dragLift)) * cell,
          extent * scene.dragScale,
        );
      }
    }
  }

  void _forge(Canvas canvas, PieceImages images, double cell, double extent) {
    final frame = scene.forgeFrame;
    final center = geometry.centerOf(scene.forgeSquare);

    if (frame.particleAlpha > 0) {
      final particles = ForgeTimeline.particles;
      for (var i = 0; i < particles.length; i++) {
        final (direction, speed) = particles[i];
        final color = i.isEven ? palette.forgeGold : palette.squareLight;
        _fill.color = color.withValues(alpha: frame.particleAlpha);
        canvas.drawCircle(
          center + direction * (frame.particleDistance * speed * cell),
          frame.particleRadius * cell,
          _fill,
        );
      }
    }

    if (frame.ringAlpha > 0) {
      final radius = frame.ringRadius * cell;
      final width = frame.ringWidth * cell;
      // A dark hairline keeps the gold ring readable on champagne squares.
      _ring
        ..strokeWidth = width + 2
        ..color = palette.markerDark.withValues(alpha: 0.35 * frame.ringAlpha);
      canvas.drawCircle(center, radius, _ring);
      _ring
        ..strokeWidth = width
        ..color = palette.forgeGold.withValues(alpha: frame.ringAlpha);
      canvas.drawCircle(center, radius, _ring);
    }

    if (frame.pawnAlpha > 0) {
      _drawPiece(
        canvas,
        images,
        scene.forgePawn,
        center,
        extent * frame.pawnScale,
        frame.pawnAlpha,
      );
    }
    if (frame.knightAlpha > 0) {
      _drawPiece(
        canvas,
        images,
        scene.forgeKnight,
        center,
        extent * frame.knightScale,
        frame.knightAlpha,
      );
    }
  }

  void _drawPiece(
    Canvas canvas,
    PieceImages images,
    int code,
    Offset center,
    double extent, [
    double opacity = 1,
  ]) {
    // Only the alpha of a paint's colour affects an image.
    _piece.color = palette.markerLight.withValues(
      alpha: opacity.clamp(0.0, 1.0),
    );
    images.draw(
      canvas,
      code,
      Rect.fromCenter(center: center, width: extent, height: extent),
      _piece,
    );
  }

  @override
  bool shouldRepaint(MotionPainter oldDelegate) =>
      oldDelegate.scene != scene ||
      oldDelegate.geometry != geometry ||
      oldDelegate.images != images ||
      oldDelegate.palette != palette ||
      oldDelegate.glide != glide;
}
