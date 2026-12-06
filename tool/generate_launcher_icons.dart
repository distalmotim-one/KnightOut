// Generates the Android launcher icons from the KnightOut brand logo.
//
//   dart run tool/generate_launcher_icons.dart
//
// CI runs this before every build, so replacing
// assets/brand/knightout_logo_1024.png is enough to update the app icon.
//
// * Adaptive icon (API 26+): `ic_launcher_foreground.png` carries the logo on
//   a 108dp transparent canvas; the background layer is the Midnight Slate
//   colour `@color/ic_launcher_background` (#101B2C) in values/colors.xml.
//   The logo is drawn at 74dp so it fills the 72dp visible mask while the
//   knight emblem stays inside the 66dp safe zone.
// * Legacy icon (API 24-25): `ic_launcher.png`, the logo as a rounded tile.
//
// The logo artwork itself is never recoloured, cropped or retouched.
import 'dart:io';

import 'package:image/image.dart' as img;

const _logoPath = 'assets/brand/knightout_logo_1024.png';
const _resDir = 'android/app/src/main/res';

const _densities = {
  'mdpi': 1.0,
  'hdpi': 1.5,
  'xhdpi': 2.0,
  'xxhdpi': 3.0,
  'xxxhdpi': 4.0,
};

void main() {
  final logo = img.decodePng(File(_logoPath).readAsBytesSync());
  if (logo == null) {
    stderr.writeln('Could not decode $_logoPath as PNG.');
    exitCode = 1;
    return;
  }
  for (final MapEntry(key: density, value: scale) in _densities.entries) {
    final dir = Directory('$_resDir/mipmap-$density')
      ..createSync(recursive: true);

    final canvas = (108 * scale).round();
    final logoSize = (74 * scale).round();
    final foreground = img.Image(width: canvas, height: canvas, numChannels: 4)
      ..clear(img.ColorRgba8(0, 0, 0, 0));
    _paste(foreground, _resize(logo, logoSize), (canvas - logoSize) ~/ 2);
    _write('${dir.path}/ic_launcher_foreground.png', foreground);

    final size = (48 * scale).round();
    final inset = (2 * scale).round(); // 44dp tile inside the 48dp icon
    final legacy = img.Image(width: size, height: size, numChannels: 4)
      ..clear(img.ColorRgba8(0, 0, 0, 0));
    _paste(
      legacy,
      _resize(logo, size - 2 * inset),
      inset,
      cornerRadius: 9 * scale,
    );
    _write('${dir.path}/ic_launcher.png', legacy);
  }
  stdout.writeln('Launcher icons generated from $_logoPath');
}

img.Image _resize(img.Image source, int size) => img.copyResize(
  source,
  width: size,
  height: size,
  interpolation: img.Interpolation.average,
);

/// Copies [tile] into [canvas] at ([offset], [offset]), optionally clipped to
/// an anti-aliased rounded square.
void _paste(
  img.Image canvas,
  img.Image tile,
  int offset, {
  double cornerRadius = 0,
}) {
  final size = tile.width;
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final coverage = cornerRadius == 0
          ? 1.0
          : _roundedCoverage(x, y, size, cornerRadius);
      if (coverage == 0) continue;
      final p = tile.getPixel(x, y);
      final alpha = (p.a / p.maxChannelValue) * coverage * 255;
      canvas.setPixelRgba(x + offset, y + offset, p.r, p.g, p.b, alpha.round());
    }
  }
}

/// Fraction of pixel (x, y) inside a rounded square, by 4×4 supersampling.
double _roundedCoverage(int x, int y, int size, double radius) {
  var inside = 0;
  for (var sy = 0; sy < 4; sy++) {
    for (var sx = 0; sx < 4; sx++) {
      final px = x + (sx + 0.5) / 4;
      final py = y + (sy + 0.5) / 4;
      final cx = px.clamp(radius, size - radius);
      final cy = py.clamp(radius, size - radius);
      final dx = px - cx, dy = py - cy;
      if (dx * dx + dy * dy <= radius * radius) inside++;
    }
  }
  return inside / 16;
}

void _write(String path, img.Image image) =>
    File(path).writeAsBytesSync(img.encodePng(image, level: 9));
