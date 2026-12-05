import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/date_math.dart';

class MoonPhasePainter extends CustomPainter {
  const MoonPhasePainter({
    required this.ageDays,
    required this.litColor,
    required this.shadowColor,
    required this.borderColor,
  });

  final double ageDays;
  final Color litColor;
  final Color shadowColor;
  final Color borderColor;

  static const double _synodicDays = 29.530588853;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 2;
    if (radius <= 0) return;

    final basePaint = Paint()..color = shadowColor;
    canvas.drawCircle(center, radius, basePaint);

    // Phase cycle in [0, 1): 0 = New Moon, 0.25 = First Quarter, 0.5 = Full Moon, 0.75 = Last Quarter.
    final cycle = (ageDays / _synodicDays) % 1.0;
    final theta = cycle * 2.0 * math.pi;
    final waxing = cycle <= 0.5;
    final cosT = math.cos(theta); // +1 new, 0 quarter, -1 full

    final clipRect = Rect.fromCircle(center: center, radius: radius);
    canvas.save();
    canvas.clipPath(Path()..addOval(clipRect));

    final litPath = Path();
    // Draw illuminated hemisphere (right half when waxing, left half when waning)
    final startAngle = waxing ? -math.pi / 2 : math.pi / 2;
    litPath.arcTo(clipRect, startAngle, math.pi, false);

    // Draw elliptical terminator curve connecting bottom back to top
    final ellipseRx = (cosT.abs() * radius).clamp(0.0, radius);
    final steps = 24;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final angle = waxing ? (math.pi / 2 - t * math.pi) : (-math.pi / 2 + t * math.pi);
      final y = center.dy + radius * math.sin(angle);
      final xCurve = math.cos(angle) * ellipseRx;
      // Between quarter & full (cosT < 0), bulge outward into shadow half; otherwise inset.
      final sign = waxing ? (cosT < 0 ? -1.0 : 1.0) : (cosT < 0 ? 1.0 : -1.0);
      final x = center.dx + sign * xCurve;
      litPath.lineTo(x, y);
    }
    litPath.close();

    final glowPaint = Paint()
      ..color = litColor.withValues(alpha: 0.22)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawPath(litPath, glowPaint);

    final litPaint = Paint()..color = litColor;
    canvas.drawPath(litPath, litPaint);
    canvas.restore();

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant MoonPhasePainter oldDelegate) =>
      oldDelegate.ageDays != ageDays ||
      oldDelegate.litColor != litColor ||
      oldDelegate.shadowColor != shadowColor;
}

class ChronoMoonPhaseBadge extends StatelessWidget {
  const ChronoMoonPhaseBadge({super.key, required this.date});

  final CivilDate date;

  @override
  Widget build(BuildContext context) {
    final jdn = ChronoMath.toJdn(date);
    final info = ChronoMath.lunarInfo(jdn);
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;

    return Row(
      children: [
        CustomPaint(
          key: const Key('moon-phase-graphic'),
          size: const Size(40, 40),
          painter: MoonPhasePainter(
            ageDays: info.ageDays,
            litColor: isDark ? const Color(0xFFFDE68A) : scheme.primary,
            shadowColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1),
            borderColor: scheme.outline.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(info.phase, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text(
                '${info.illuminationPct.toStringAsFixed(0)}% lit · Age ${info.ageDays.toStringAsFixed(1)}d',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
