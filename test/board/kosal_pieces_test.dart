import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/board/kosal_pieces.dart';
import 'package:knightout/engine/engine.dart';

/// Byte length and FNV-1a hash of the official lila files.
const _official = {
  'wK': (1639, 0xDBDF0238),
  'wQ': (4122, 0xE350465F),
  'wR': (642, 0xCAA84274),
  'wB': (1004, 0x16FB78D5),
  'wN': (1248, 0x27D7DF63),
  'wP': (1062, 0xA12891E2),
  'bK': (815, 0x0ACC5AB9),
  'bQ': (1317, 0xB2A19FDB),
  'bR': (556, 0x02018233),
  'bB': (768, 0xF7123C6A),
  'bN': (616, 0xDC79CAC3),
  'bP': (703, 0x97D3163F),
};

int _fnv1a(List<int> bytes) {
  var hash = 0x811C9DC5;
  for (final byte in bytes) {
    hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
  }
  return hash;
}

final _allPieces = [
  for (final side in Side.values)
    for (final kind in PieceKind.values) Piece(side, kind),
];

void main() {
  group('inlineSvgClassStyles', () {
    test('moves class rules onto the elements as inline styles', () {
      const svg =
          '<svg><style>.st1{fill:#fff}.st2{fill:#cfcecf}</style>'
          '<path d="M0" class="st1"/><path class="st2" d="M1"/>'
          '<path d="M2"/></svg>';
      expect(
        inlineSvgClassStyles(svg),
        '<svg><path d="M0" style="fill:#fff"/>'
        '<path d="M1" style="fill:#cfcecf"/><path d="M2"/></svg>',
      );
    });

    test('handles grouped selectors, several classes and inline styles', () {
      const svg =
          '<svg><style>.a,.b{fill:red}.c{stroke:blue}</style>'
          '<g class="a c" style="opacity:.5"><rect class="b"/></g></svg>';
      expect(
        inlineSvgClassStyles(svg),
        '<svg><g style="fill:red;stroke:blue;opacity:.5">'
        '<rect style="fill:red"/></g></svg>',
      );
    });

    test('leaves an SVG without a <style> element unchanged', () {
      const svg = '<svg viewBox="0 0 81 81"><path d="M0" fill="#000"/></svg>';
      expect(inlineSvgClassStyles(svg), svg);
    });
  });

  group('Kosal piece set', () {
    test('ships the 12 official lila files, unmodified', () {
      expect(_allPieces, hasLength(12));
      for (final piece in _allPieces) {
        final path = kosalAssetFor(piece);
        final name = path.split('/').last.replaceAll('.svg', '');
        final bytes = File(path).readAsBytesSync();
        final (length, hash) = _official[name]!;
        expect(bytes.length, length, reason: path);
        expect(_fnv1a(bytes), hash, reason: path);
      }
    });

    test('loses every CSS class once inlined', () {
      for (final piece in _allPieces) {
        final inlined = inlineSvgClassStyles(
          File(kosalAssetFor(piece)).readAsStringSync(),
        );
        expect(inlined, isNot(contains('<style')));
        expect(inlined, isNot(contains('class=')));
      }
    });

    test('LICENSE.txt credits lila and states the licence', () {
      final license = File('$kosalAssetDir/LICENSE.txt').readAsStringSync();
      expect(license, contains('lichess-org/lila'));
      expect(license, contains('public/piece/kosal'));
      expect(license, contains('AGPL-3.0-or-later'));
      expect(license, contains('the lila authors'));
      expect(license, contains('unmodified'));
    });

    testWidgets('loads every piece as an 81 × 81 vector picture', (
      tester,
    ) async {
      final pieces = await PieceSet.load();
      for (final piece in _allPieces) {
        expect(pieces.pictureOf(piece.code).size, const ui.Size(81, 81));
      }
    });

    testWidgets('keeps the loaded set (not a future) for later callers', (
      tester,
    ) async {
      // A future cached in one test's fake-async zone would never complete
      // in the next test; the loaded value is returned synchronously instead.
      final pieces = await PieceSet.load();
      expect(PieceSet.cached(), same(pieces));
      final again = PieceSet.load();
      expect(again, isA<SynchronousFuture<PieceSet>>());
      expect(await again, same(pieces));
    });

    testWidgets('draws white pieces light and black pieces dark', (
      tester,
    ) async {
      final pieces = await PieceSet.load();
      Future<double> lightShare(int code) async {
        final images = pieces.rasterize(81);
        final recorder = ui.PictureRecorder();
        images.draw(
          ui.Canvas(recorder),
          code,
          const ui.Rect.fromLTWH(0, 0, 81, 81),
          ui.Paint(),
        );
        final image = await recorder.endRecording().toImage(81, 81);
        final data = (await image.toByteData())!;
        images.dispose();
        var opaque = 0, light = 0;
        for (var i = 0; i < data.lengthInBytes; i += 4) {
          if (data.getUint8(i + 3) < 250) continue;
          opaque++;
          final luma =
              0.2126 * data.getUint8(i) +
              0.7152 * data.getUint8(i + 1) +
              0.0722 * data.getUint8(i + 2);
          if (luma > 180) light++;
        }
        return light / opaque;
      }

      await tester.runAsync(() async {
        // wK and wQ take their white fills from CSS classes.
        for (final kind in [PieceKind.king, PieceKind.queen, PieceKind.pawn]) {
          expect(
            await lightShare(Piece(Side.white, kind).code),
            greaterThan(0.5),
            reason: 'white $kind',
          );
          expect(
            await lightShare(Piece(Side.black, kind).code),
            lessThan(0.2),
            reason: 'black $kind',
          );
        }
      });
    });
  });
}
