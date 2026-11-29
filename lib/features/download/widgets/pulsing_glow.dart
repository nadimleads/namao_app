import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:videodownloader/app/app_theme.dart';

/// A soft red-to-orange glow around [child]: a few gentle pulses when it first shows (to catch
/// the eye: the Update button, the logo that opens the side menu), then a steady glow. A glow
/// that never stopped would keep redrawing the page for as long as it is open.
class PulsingGlow extends StatefulWidget {
  const PulsingGlow({
    super.key,
    required this.child,
    required this.borderRadius,
    this.pulses = 3,
    this.strength = 1,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final int pulses;

  /// 1 for the Update button; less for a calmer glow.
  final double strength;

  @override
  State<PulsingGlow> createState() => _PulsingGlowState();
}

class _PulsingGlowState extends State<PulsingGlow> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1600 * widget.pulses),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !MediaQuery.disableAnimationsOf(context)) _pulse.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glow = AppTheme.accent.colors.first;
    final k = widget.strength;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        // 0 → 1 → 0, [pulses] times over the animation, ending at rest.
        final t = _pulse.isAnimating ? 0.5 - 0.5 * math.cos(2 * math.pi * widget.pulses * _pulse.value) : 0.0;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius,
            boxShadow: [
              BoxShadow(
                color: glow.withValues(alpha: (0.45 + 0.3 * t) * k),
                blurRadius: (14 + 10 * t) * k,
                spreadRadius: 1.5 * t * k,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
