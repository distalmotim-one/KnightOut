import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Timing and shape of the board's motion, kept apart from the widgets so it
/// can be unit-tested.
abstract final class BoardMotion {
  /// Critically damped glide spring (ω = 52.5 rad/s): a move lands in about
  /// 160 ms with no overshoot past its square.
  static const SpringDescription glideSpring = SpringDescription(
    mass: 1,
    stiffness: 2756.25,
    damping: 105,
  );

  /// Settles the glide once it is within 0.2 % of a square of its target.
  static const Tolerance glideTolerance = Tolerance(
    distance: 0.002,
    velocity: 0.5,
  );

  /// Progress 0 → 1 of one glide.
  static SpringSimulation glide() =>
      SpringSimulation(glideSpring, 0, 1, 0, tolerance: glideTolerance);

  /// Scale of a piece while the finger holds it on its square.
  static const double liftScale = 1.08;

  /// Scale of a piece dragged by touch, so it shows around the finger.
  static const double dragScaleTouch = 1.3;

  /// How far above a touch point a dragged piece floats, in squares.
  static const double dragLiftTouch = 0.35;

  /// Opacity of the piece left on its square while it is dragged.
  static const double ghostOpacity = 0.32;

  /// Movement (logical pixels) before a press becomes a drag.
  static const double dragSlop = 6;
}

/// The 380 ms Pawn → Knight forge:
///
/// * 0–100 ms: gold burst (and a medium haptic impact);
/// * 100–250 ms: a champagne-gold ring opens while the pawn shrinks and
///   cross-morphs into the knight;
/// * 250–380 ms: the knight springs past full size and settles, the board
///   shakes by up to 2 lp (and a heavy haptic impact).
abstract final class ForgeTimeline {
  static const Duration duration = Duration(milliseconds: 380);
  static const double totalMs = 380;
  static const double burstEndMs = 100;
  static const double morphEndMs = 250;

  /// The heavy impact fires as the knight lands.
  static const double impactMs = morphEndMs;

  /// Number of burst particles.
  static const int particleCount = 14;

  /// Unit direction and speed factor of each particle.
  static final List<(Offset, double)> particles = List.generate(particleCount, (
    i,
  ) {
    final jitter = math.sin(i * 12.9898) * 0.22;
    final angle = (i + 0.5) / particleCount * 2 * math.pi + jitter;
    final speed = 0.8 + 0.35 * (0.5 + 0.5 * math.sin(i * 78.233));
    return (Offset(math.cos(angle), math.sin(angle)), speed);
  }, growable: false);

  static final SpringSimulation _overshoot = SpringSimulation(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 1156, ratio: 0.5),
    0,
    0,
    7.6,
  );

  /// Fills [out] with the forge's look [ms] milliseconds in.
  static void evaluate(double ms, ForgeFrame out) {
    final t = ms.clamp(0.0, totalMs);

    // Burst: particles shoot out during the first 100 ms, then fade.
    final fly = Curves.easeOutCubic.transform((t / 140).clamp(0.0, 1.0));
    out
      ..particleDistance = 0.16 + 0.46 * fly
      ..particleAlpha = t <= burstEndMs
          ? 1
          : 1 - ((t - burstEndMs) / 100).clamp(0.0, 1.0)
      ..particleRadius = 0.06 * (1 - 0.5 * (t / 200).clamp(0.0, 1.0));

    // Ring and cross-morph.
    final ring = ((t - burstEndMs) / (morphEndMs - burstEndMs)).clamp(0.0, 1.0);
    final ringEase = Curves.easeOutCubic.transform(ring);
    out
      ..ringRadius = 0.3 + 0.28 * ringEase
      ..ringWidth = 0.075 - 0.05 * ringEase
      ..ringAlpha = t < burstEndMs
          ? 0
          : (1 - ring) * (ring < 0.15 ? ring / 0.15 : 1);

    final pawnFade = ((t - burstEndMs) / 100).clamp(0.0, 1.0);
    final knightIn = ((t - 130) / 120).clamp(0.0, 1.0);
    out
      ..pawnAlpha = 1 - pawnFade
      ..pawnScale = 1 - 0.28 * Curves.easeIn.transform(pawnFade)
      ..knightAlpha = Curves.easeOut.transform(knightIn)
      ..knightScale = 0.72 + 0.28 * Curves.easeOutCubic.transform(knightIn);

    // Landing: spring overshoot and a short shake.
    if (t >= morphEndMs) {
      final u = (t - morphEndMs) / (totalMs - morphEndMs);
      final window =
          1 - Curves.easeIn.transform(((u - 0.7) / 0.3).clamp(0.0, 1.0));
      out
        ..knightAlpha = 1
        ..knightScale = 1 + _overshoot.x((t - morphEndMs) / 1000) * window
        ..shake = Offset(
          2 * (1 - u) * math.sin(u * 6 * math.pi),
          1.2 * (1 - u) * math.sin(u * 4 * math.pi),
        );
    } else {
      out.shake = Offset.zero;
    }
    if (t >= totalMs) {
      out
        ..knightScale = 1
        ..shake = Offset.zero;
    }
  }
}

/// One evaluated moment of the forge (lengths in squares).
class ForgeFrame {
  double particleDistance = 0;
  double particleRadius = 0;
  double particleAlpha = 0;
  double ringRadius = 0;
  double ringWidth = 0;
  double ringAlpha = 0;
  double pawnScale = 1;
  double pawnAlpha = 1;
  double knightScale = 1;
  double knightAlpha = 0;
  Offset shake = Offset.zero;
}
