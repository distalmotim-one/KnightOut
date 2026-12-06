import 'package:flutter/physics.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:knightout/app/brand.dart';
import 'package:knightout/app/theme/chess_theme.dart';
import 'package:knightout/board/kosal_pieces.dart';
import 'package:material_ui/material_ui.dart';

/// Meta-style launch screen: the logo springs in at the centre, the gold
/// wordmark rises above the bottom safe inset, then the app moves on.
///
/// * logo: spring scale + fade, ~450 ms;
/// * wordmark: fade + 8 lp slide-up, ~250 ms, staggered after the logo;
/// * continues to [next] after [duration] (~1.3 s), or at once on a tap;
/// * with `MediaQuery.disableAnimations` everything is shown still and the
///   route change is instant.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.next,
    this.duration = const Duration(milliseconds: 1300),
  });

  /// The screen shown after the splash.
  final Widget next;

  /// How long the splash stays before moving on.
  final Duration duration;

  /// Logo entrance (spring scale and fade).
  static const Duration logoDuration = Duration(milliseconds: 450);

  /// Wordmark entrance, starting [wordmarkDelay] after the logo.
  static const Duration wordmarkDuration = Duration(milliseconds: 250);
  static const Duration wordmarkDelay = Duration(milliseconds: 200);

  /// Fade from the splash into [next] (zero with reduced motion).
  static const Duration transitionDuration = Duration(milliseconds: 280);

  /// Distance the wordmark rises while it fades in.
  static const double wordmarkRise = 8;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..addStatusListener(_onStatus);

  late final Animation<double> _logoOpacity = CurvedAnimation(
    parent: _controller,
    curve: _interval(Duration.zero, const Duration(milliseconds: 300)),
  );
  late final Animation<double> _logoScale = Tween<double>(begin: 0.82, end: 1)
      .animate(
        CurvedAnimation(
          parent: _controller,
          curve: _interval(
            Duration.zero,
            SplashScreen.logoDuration,
            curve: const _SpringCurve(),
          ),
        ),
      );
  late final Animation<double> _wordmark = CurvedAnimation(
    parent: _controller,
    curve: _interval(
      SplashScreen.wordmarkDelay,
      SplashScreen.wordmarkDelay + SplashScreen.wordmarkDuration,
      curve: Curves.easeOutCubic,
    ),
  );

  bool _left = false;

  Interval _interval(
    Duration begin,
    Duration end, {
    Curve curve = Curves.easeOut,
  }) {
    final total = widget.duration.inMicroseconds;
    return Interval(
      (begin.inMicroseconds / total).clamp(0.0, 1.0),
      (end.inMicroseconds / total).clamp(0.0, 1.0),
      curve: curve,
    );
  }

  @override
  void initState() {
    super.initState();
    _controller.forward();
    // Have the Kosal pieces ready by the time the board appears.
    PieceSet.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _leave();
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    _controller.stop();
    final instant = MediaQuery.disableAnimationsOf(context);
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: '/game'),
        transitionDuration: instant
            ? Duration.zero
            : SplashScreen.transitionDuration,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (context, animation, secondaryAnimation) => widget.next,
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final size = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final logoSize = (size.shortestSide * 0.42).clamp(120.0, 200.0);
    final wordmarkWidth = (size.shortestSide * 0.38).clamp(120.0, 180.0);
    final Animation<double> logoOpacity = still
        ? kAlwaysCompleteAnimation
        : _logoOpacity;
    final Animation<double> logoScale = still
        ? kAlwaysCompleteAnimation
        : _logoScale;
    final Animation<double> wordmark = still
        ? kAlwaysCompleteAnimation
        : _wordmark;

    return AnnotatedRegion(
      value: ChessTheme.systemUi,
      child: Scaffold(
        backgroundColor: ChessTheme.surface,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _leave,
          child: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                Center(
                  child: FadeTransition(
                    opacity: logoOpacity,
                    // Screen readers get the name from the first frame, not
                    // only once the fade is under way.
                    alwaysIncludeSemantics: true,
                    child: ScaleTransition(
                      scale: logoScale,
                      child: Semantics(
                        label: Brand.name,
                        image: true,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(logoSize * 0.22),
                          child: Image(
                            image: ResizeImage(
                              const AssetImage(Brand.logo),
                              width: (logoSize * dpr).round(),
                              policy: ResizeImagePolicy.fit,
                            ),
                            width: logoSize,
                            height: logoSize,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                            excludeFromSemantics: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 28),
                    child: FadeTransition(
                      opacity: wordmark,
                      child: AnimatedBuilder(
                        animation: wordmark,
                        builder: (context, child) => Transform.translate(
                          offset: Offset(
                            0,
                            SplashScreen.wordmarkRise * (1 - wordmark.value),
                          ),
                          child: child,
                        ),
                        child: SvgPicture.asset(
                          Brand.wordmarkGold,
                          width: wordmarkWidth,
                          height: wordmarkWidth / Brand.wordmarkAspectRatio,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An underdamped spring (12 % overshoot) that settles within its interval.
class _SpringCurve extends Curve {
  const _SpringCurve();

  static final SpringSimulation _spring = SpringSimulation(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 200, ratio: 0.55),
    0,
    1,
    0,
  );

  /// Real time the curve spans, matching [SplashScreen.logoDuration].
  static const double _seconds = 0.45;

  @override
  double transformInternal(double t) => _spring.x(t * _seconds);
}
