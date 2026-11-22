import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_info.dart';
import 'package:videodownloader/app/app_theme.dart';
import 'package:videodownloader/widgets/app_logo.dart';

/// Picks up where Android's splash (logo only) ends: the logo settles, "Namao" and a
/// tagline slide in under it, then everything fades into the app. About 1.6 seconds.
/// The app is built underneath from the start, so the engine starts at the same time.
class IntroSplash extends StatefulWidget {
  const IntroSplash({super.key, required this.child});

  final Widget child;

  @override
  State<IntroSplash> createState() => _IntroSplashState();
}

class _IntroSplashState extends State<IntroSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _c =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1600),
        )..addStatusListener((s) {
          if (s == AnimationStatus.completed && mounted) {
            setState(() => _done = true);
          }
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _done) return;
    // "Remove animations" in Android's accessibility settings: just a short fade.
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.duration = const Duration(milliseconds: 400);
    }
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Animation<double> _part(
    double from,
    double to, [
    Curve curve = Curves.easeOutCubic,
  ]) => CurvedAnimation(
    parent: _c,
    curve: Interval(from, to, curve: curve),
  );

  /// Keeps the page under the intro alive when the intro goes away. Without it the page
  /// was built a second time and forgot everything from the first seconds, such as a link
  /// shared into the app while it was closed.
  final _pageKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final page = KeyedSubtree(key: _pageKey, child: widget.child);
    if (_done) return page;
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final logo = _part(0, 0.35, Curves.easeOutBack);
    final name = _part(0.15, 0.5);
    final tagline = _part(0.3, 0.65);
    final out = _part(0.82, 1, Curves.easeIn);

    return Stack(
      children: [
        page,
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) => IgnorePointer(
            ignoring: out.value > 0.5,
            child: Opacity(
              opacity: 1 - out.value,
              child: Material(
                color: scheme.surface,
                child: Stack(
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: 0.8 + 0.2 * logo.value,
                            child: const AppLogo(size: 104),
                          ),
                          const SizedBox(height: 28),
                          _SlideIn(
                            t: name.value,
                            child: ShaderMask(
                              blendMode: BlendMode.srcIn,
                              shaderCallback: (r) =>
                                  AppTheme.accent.createShader(r),
                              child: Text(
                                AppInfo.name,
                                style: text.displaySmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          _SlideIn(
                            t: tagline.value,
                            child: Text(
                              'Save any video or audio',
                              style: text.bodyLarge?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 24 + MediaQuery.paddingOf(context).bottom,
                      child: Opacity(
                        opacity: tagline.value,
                        child: Text(
                          'by ${AppInfo.developer}',
                          textAlign: TextAlign.center,
                          style: text.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fades in while rising a little; [t] goes 0 → 1.
class _SlideIn extends StatelessWidget {
  const _SlideIn({required this.t, required this.child});

  final double t;
  final Widget child;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: t.clamp(0, 1),
    child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
  );
}
