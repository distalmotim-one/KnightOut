import 'package:flutter_test/flutter_test.dart';
import 'package:knightout/board/motion.dart';

void main() {
  group('glide', () {
    test('settles in 140–180 ms without overshooting its square', () {
      final spring = BoardMotion.glide();
      double? settledAt;
      for (var ms = 0; ms <= 400; ms++) {
        final t = ms / 1000;
        expect(spring.x(t), lessThanOrEqualTo(1.0 + 1e-9));
        if (settledAt == null && spring.isDone(t)) settledAt = t;
      }
      expect(settledAt, isNotNull);
      expect(settledAt, inInclusiveRange(0.14, 0.18));
      // Most of the way there well before it settles: snappy.
      expect(spring.x(0.08), greaterThan(0.9));
    });
  });

  group('forge timeline', () {
    ForgeFrame at(double ms) {
      final frame = ForgeFrame();
      ForgeTimeline.evaluate(ms, frame);
      return frame;
    }

    test('lasts 350–400 ms', () {
      expect(ForgeTimeline.totalMs, inInclusiveRange(350, 400));
      expect(ForgeTimeline.duration.inMilliseconds, ForgeTimeline.totalMs);
    });

    test('0–100 ms: burst only, the pawn untouched', () {
      final burst = at(60);
      expect(burst.particleAlpha, 1);
      expect(burst.ringAlpha, 0);
      expect(burst.pawnAlpha, 1);
      expect(burst.pawnScale, 1);
      expect(burst.knightAlpha, 0);
      expect(burst.shake, Offset.zero);
    });

    test('100–250 ms: gold ring while the pawn morphs into the knight', () {
      final morph = at(180);
      expect(morph.ringAlpha, greaterThan(0));
      expect(morph.pawnAlpha, inExclusiveRange(0, 1));
      expect(morph.pawnScale, lessThan(1));
      expect(morph.knightAlpha, inExclusiveRange(0, 1));
      expect(morph.knightScale, lessThan(1));
      expect(at(250).pawnAlpha, 0);
    });

    test('250–380 ms: spring overshoot and a shake of at most 2 lp', () {
      var peak = 0.0;
      var shook = false;
      for (var ms = 0.0; ms <= ForgeTimeline.totalMs; ms += 1) {
        final frame = at(ms);
        expect(frame.shake.dx.abs(), lessThanOrEqualTo(2));
        expect(frame.shake.dy.abs(), lessThanOrEqualTo(2));
        if (ms < ForgeTimeline.morphEndMs) {
          expect(frame.shake, Offset.zero);
        } else {
          peak = frame.knightScale > peak ? frame.knightScale : peak;
          shook = shook || frame.shake != Offset.zero;
        }
      }
      expect(peak, inInclusiveRange(1.06, 1.16));
      expect(shook, isTrue);
      final end = at(ForgeTimeline.totalMs);
      expect(end.knightScale, 1);
      expect(end.knightAlpha, 1);
      expect(end.shake, Offset.zero);
    });
  });
}
