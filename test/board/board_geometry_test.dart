import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/board/board_geometry.dart';
import 'package:knightout/engine/engine.dart';

void main() {
  const geometry = BoardGeometry(cell: 50);
  const flipped = BoardGeometry(cell: 50, flipped: true);

  test('the board is 6 × 8 square cells (3:4)', () {
    expect(geometry.size, const Size(300, 400));
    expect(geometry.size.width / geometry.size.height, 6 / 8);
  });

  test("White's back rank is at the bottom, a-file on the left", () {
    expect(geometry.rectOf(Square.a1), const Rect.fromLTWH(0, 350, 50, 50));
    expect(geometry.rectOf(Square.f1), const Rect.fromLTWH(250, 350, 50, 50));
    expect(geometry.rectOf(Square.a8), const Rect.fromLTWH(0, 0, 50, 50));
    expect(geometry.rectOf(Square.f8), const Rect.fromLTWH(250, 0, 50, 50));
  });

  test('flipping turns the board around', () {
    expect(flipped.rectOf(Square.a1), const Rect.fromLTWH(250, 0, 50, 50));
    expect(flipped.rectOf(Square.f8), const Rect.fromLTWH(0, 350, 50, 50));
  });

  test('squareAt inverts rectOf and rejects points off the board', () {
    for (final g in [geometry, flipped]) {
      for (var square = 0; square < Square.count; square++) {
        expect(g.squareAt(g.centerOf(square)), square);
        expect(g.squareAt(g.rectOf(square).topLeft), square);
      }
      expect(g.squareAt(const Offset(-1, 10)), -1);
      expect(g.squareAt(const Offset(10, 400)), -1);
      expect(g.squareAt(const Offset(300, 10)), -1);
    }
  });

  test('cell units are independent of the cell size', () {
    const big = BoardGeometry(cell: 80);
    final c4 = Square.parse('c4');
    expect(big.centerUnits(c4), geometry.centerUnits(c4));
    expect(big.toUnits(big.centerOf(c4)), big.centerUnits(c4));
  });
}
