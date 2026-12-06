import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:knightout/engine/engine.dart';

/// Folder of the official lichess "kosal" SVGs (see LICENSE.txt there).
const String kosalAssetDir = 'assets/pieces/kosal';

/// Asset path of [piece], e.g. `assets/pieces/kosal/wN.svg`.
String kosalAssetFor(Piece piece) =>
    '$kosalAssetDir/${piece.side == Side.white ? 'w' : 'b'}'
    '${piece.kind.letter.toUpperCase()}.svg';

/// Share of a square's side that a piece covers (spec: 86–90 %).
const double pieceScale = 0.88;

final RegExp _styleElement = RegExp(r'<style[^>]*>([\s\S]*?)</style>');
final RegExp _cssRule = RegExp(r'([^{}]+)\{([^{}]*)\}');
final RegExp _startTag = RegExp(r'<[A-Za-z][^<>]*>');
final RegExp _classAttribute = RegExp(r'''\sclass\s*=\s*(["'])(.*?)\1''');
final RegExp _styleAttribute = RegExp(r'''\sstyle\s*=\s*(["'])(.*?)\1''');

/// Moves the CSS class rules of an SVG's `<style>` element onto the matching
/// elements as inline `style` attributes, and drops the `<style>` element.
///
/// `flutter_svg` ignores `<style>` elements and `class` attributes, which
/// would paint 7 of the 12 Kosal pieces with the wrong (default black)
/// fills. Only simple class selectors (`.st1{fill:#fff}`, also grouped as
/// `.a,.b{…}`) are supported, which is all the Kosal files use. An existing
/// inline style keeps precedence over class rules, as in CSS.
String inlineSvgClassStyles(String svg) {
  final rules = <String, String>{};
  final stripped = svg.replaceAllMapped(_styleElement, (match) {
    for (final rule in _cssRule.allMatches(match.group(1)!)) {
      final declarations = rule.group(2)!.trim();
      for (final selector in rule.group(1)!.split(',')) {
        final name = selector.trim();
        if (!name.startsWith('.') || name.contains(RegExp(r'[\s>+~:\[]'))) {
          continue;
        }
        final className = name.substring(1);
        final previous = rules[className];
        rules[className] = previous == null
            ? declarations
            : '$previous;$declarations';
      }
    }
    return '';
  });
  if (rules.isEmpty) return stripped;

  return stripped.replaceAllMapped(_startTag, (match) {
    final tag = match.group(0)!;
    final classMatch = _classAttribute.firstMatch(tag);
    if (classMatch == null) return tag;
    final declarations = [
      for (final className in classMatch.group(2)!.trim().split(RegExp(r'\s+')))
        ?rules[className],
    ].join(';');
    var result = tag.replaceRange(classMatch.start, classMatch.end, '');
    if (declarations.isEmpty) return result;
    final styleMatch = _styleAttribute.firstMatch(result);
    if (styleMatch == null) {
      final insertAt = result.endsWith('/>')
          ? result.length - 2
          : result.length - 1;
      return '${result.substring(0, insertAt)} style="$declarations"'
          '${result.substring(insertAt)}';
    }
    final quote = styleMatch.group(1)!;
    result = result.replaceRange(
      styleMatch.start,
      styleMatch.end,
      ' style=$quote$declarations;${styleMatch.group(2)}$quote',
    );
    return result;
  });
}

/// Loads a Kosal SVG asset with its CSS class rules inlined (see
/// [inlineSvgClassStyles]). The asset bytes themselves stay untouched.
@immutable
class KosalSvgLoader extends SvgLoader<String> {
  const KosalSvgLoader(this.assetName, {this.assetBundle});

  final String assetName;

  /// Bundle to read from; [DefaultAssetBundle] (or [rootBundle]) when null.
  final AssetBundle? assetBundle;

  AssetBundle _bundle(BuildContext? context) =>
      assetBundle ??
      (context == null ? rootBundle : DefaultAssetBundle.of(context));

  @override
  Future<String?> prepareMessage(BuildContext? context) =>
      _bundle(context).loadString(assetName);

  @override
  bool get provideSvgInIsolate => false;

  @override
  String provideSvg(String? message) => inlineSvgClassStyles(message!);

  @override
  bool operator ==(Object other) =>
      other is KosalSvgLoader &&
      other.assetName == assetName &&
      other.assetBundle == assetBundle;

  @override
  int get hashCode => Object.hash(assetName, assetBundle);

  @override
  String toString() => 'KosalSvgLoader($assetName)';
}

/// The twelve Kosal pieces as vector pictures, indexed by engine piece code.
final class PieceSet {
  PieceSet._(this._pictures);

  /// Index `code + 6` (code −6…6, 0 unused).
  final List<PictureInfo?> _pictures;

  static final Expando<PieceSet> _loaded = Expando();

  /// The pieces of [bundle] if they are loaded already, otherwise null.
  static PieceSet? cached([AssetBundle? bundle]) =>
      _loaded[bundle ?? rootBundle];

  /// Loads every Kosal piece of [bundle] once; later calls complete
  /// synchronously with the same set.
  ///
  /// Only the loaded set is kept, never the [Future]: a future belongs to
  /// the zone that created it, so one created inside a widget test's fake
  /// async zone would never complete for a later test.
  static Future<PieceSet> load([AssetBundle? bundle]) {
    final source = bundle ?? rootBundle;
    final loaded = _loaded[source];
    if (loaded != null) return SynchronousFuture<PieceSet>(loaded);
    return _load(source).then((set) {
      final first = _loaded[source];
      if (first == null) return _loaded[source] = set;
      set._dispose(); // A concurrent load finished first.
      return first;
    });
  }

  static Future<PieceSet> _load(AssetBundle bundle) async {
    final pictures = List<PictureInfo?>.filled(13, null);
    for (final side in Side.values) {
      for (final kind in PieceKind.values) {
        final piece = Piece(side, kind);
        pictures[piece.code + 6] = await vg.loadPicture(
          KosalSvgLoader(kosalAssetFor(piece), assetBundle: bundle),
          null,
        );
      }
    }
    return PieceSet._(pictures);
  }

  void _dispose() {
    for (final info in _pictures) {
      info?.picture.dispose();
    }
  }

  /// The vector picture of the piece with engine [code].
  PictureInfo pictureOf(int code) => _pictures[code + 6]!;

  /// Draws the piece with engine [code] as vectors, filling [rect].
  void paintVector(Canvas canvas, int code, Rect rect) {
    final info = pictureOf(code);
    canvas
      ..save()
      ..translate(rect.left, rect.top)
      ..scale(rect.width / info.size.width, rect.height / info.size.height)
      ..drawPicture(info.picture)
      ..restore();
  }

  /// Rasterizes every piece to a [pixels]-wide square image.
  PieceImages rasterize(int pixels) {
    final images = List<ui.Image?>.filled(13, null);
    for (var code = -6; code <= 6; code++) {
      if (code == 0) continue;
      final info = pictureOf(code);
      final recorder = ui.PictureRecorder();
      Canvas(recorder)
        ..scale(pixels / info.size.width, pixels / info.size.height)
        ..drawPicture(info.picture);
      final picture = recorder.endRecording();
      images[code + 6] = picture.toImageSync(pixels, pixels);
      picture.dispose();
    }
    return PieceImages._(images, pixels);
  }
}

/// Raster copies of the twelve pieces at one device-pixel size, so the board
/// layers draw each piece as a single textured quad (cheap on Impeller,
/// which re-renders every layer each frame).
final class PieceImages {
  PieceImages._(this._images, this.pixels)
    : _source = Rect.fromLTWH(0, 0, pixels.toDouble(), pixels.toDouble());

  final List<ui.Image?> _images;
  final Rect _source;

  /// Side of every image, in device pixels.
  final int pixels;

  /// Draws piece [code] scaled to [destination].
  void draw(Canvas canvas, int code, Rect destination, Paint paint) {
    final image = _images[code + 6];
    if (image != null) canvas.drawImageRect(image, _source, destination, paint);
  }

  void dispose() {
    for (final image in _images) {
      image?.dispose();
    }
    _images.fillRange(0, _images.length, null);
  }
}
