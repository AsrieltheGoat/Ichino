import 'dart:math' as math;

import 'package:flutter/material.dart';

class EraBusyIndicator extends StatelessWidget {
  const EraBusyIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    const ring = CustomPaint(size: Size.square(20), painter: _EraRingPainter());
    if (MediaQuery.disableAnimationsOf(context)) return ring;
    return RepeatingAnimationBuilder<double>(
      animatable: Tween(begin: 0, end: 2 * math.pi),
      duration: const Duration(milliseconds: 1400),
      builder: (context, angle, child) =>
          Transform.rotate(angle: angle, child: child),
      child: ring,
    );
  }
}

class _EraRingPainter extends CustomPainter {
  const _EraRingPainter();

  static const _gradient = SweepGradient(
    colors: [
      Color(0xFFFF2636),
      Color(0xFFFF8213),
      Color(0xFFFFDE16),
      Color(0xFFFFEB28),
      Color(0xFF18DF56),
      Color(0xFF00CA86),
      Color(0xFF21AEFF),
      Color(0xFF4285FF),
      Color(0xFF9662FF),
      Color(0xFFFF2887),
      Color(0xFFFF2636),
    ],
    stops: [0, 0.10, 0.21, 0.30, 0.43, 0.52, 0.63, 0.75, 0.82, 0.90, 1],
  );

  @override
  void paint(Canvas canvas, Size size) {
    final diameter = size.shortestSide;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = diameter * 0.2
      ..shader = _gradient.createShader(Offset.zero & size);
    canvas.drawCircle(size.center(Offset.zero), diameter * 0.4, paint);
  }

  @override
  bool shouldRepaint(_EraRingPainter oldDelegate) => false;
}

/// Blend cyan through the theme color to blue-violet along the bottom and fade upward into the card.
class EraBackdrop extends StatelessWidget {
  const EraBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final surface = scheme.surfaceContainerLow;
    final seed = HSLColor.fromColor(
      dark ? scheme.inversePrimary : scheme.primary,
    );
    Color tint(double shift, double opacity) {
      return seed
          .withHue((seed.hue + shift) % 360)
          .withLightness(dark ? 0.52 : 0.65)
          .withAlpha(opacity)
          .toColor();
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            tint(-30, 0.32),
            tint(0, 0.48),
            tint(32, 0.54),
            tint(76, 0.42),
          ],
          stops: const [0, 0.42, 0.78, 1],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              surface,
              surface.withValues(alpha: 0.78),
              surface.withValues(alpha: 0),
            ],
            stops: const [0.24, 0.54, 1],
          ),
        ),
      ),
    );
  }
}
