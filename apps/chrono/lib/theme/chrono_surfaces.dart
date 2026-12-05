import 'dart:ui';
import 'package:flutter/material.dart';
import 'chrono_themes.dart';

class ChronoAtmosphericBackground extends StatelessWidget {
  const ChronoAtmosphericBackground({
    super.key,
    required this.spec,
    required this.child,
  });

  final ChronoThemeSpec spec;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: spec.backgroundGradient,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.82, -0.78),
                  radius: 0.95,
                  colors: [
                    spec.accent.withValues(alpha: spec.isDark ? 0.16 : 0.10),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.88, 0.82),
                  radius: 0.90,
                  colors: [
                    spec.secondaryAccent.withValues(alpha: spec.isDark ? 0.14 : 0.08),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class ChronoGlassPanel extends StatelessWidget {
  const ChronoGlassPanel({
    super.key,
    required this.spec,
    required this.child,
    this.padding = const EdgeInsets.all(12),
  });

  final ChronoThemeSpec spec;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(spec.cardRadius);
    final panel = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: spec.surface.withValues(alpha: spec.surfaceOpacity),
        borderRadius: radius,
        border: Border.all(color: spec.border.withValues(alpha: 0.85)),
        boxShadow: [
          BoxShadow(
            color: (spec.isDark ? Colors.black : spec.border).withValues(alpha: spec.isDark ? 0.28 : 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );

    if (!spec.useGlassBlur || spec.blurSigma <= 0) {
      return panel;
    }
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: spec.blurSigma, sigmaY: spec.blurSigma),
        child: panel,
      ),
    );
  }
}
