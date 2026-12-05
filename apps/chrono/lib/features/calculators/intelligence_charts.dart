import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/date_math.dart';
import '../views/moon_phase_painter.dart';

class DstTimelineScenario {
  const DstTimelineScenario({
    required this.id,
    required this.label,
    required this.zoneId,
    required this.beforeDate,
    required this.afterDate,
    required this.deltaSeconds,
    required this.summary,
  });

  final String id;
  final String label;
  final String zoneId;
  final CivilDate beforeDate;
  final CivilDate afterDate;
  final int deltaSeconds;
  final String summary;

  static const List<DstTimelineScenario> presets = [
    DstTimelineScenario(
      id: 'us_spring',
      label: 'US Spring Forward (Mar 2026)',
      zoneId: 'America/New_York',
      beforeDate: CivilDate(2026, 3, 7),
      afterDate: CivilDate(2026, 3, 8),
      deltaSeconds: 82800,
      summary: 'UTC-5 -> UTC-4: +1 CalendarDay = 23h elapsed (82,800s); +86,400s lands at 13:00 EDT',
    ),
    DstTimelineScenario(
      id: 'us_fall',
      label: 'US Fall Back (Nov 2026)',
      zoneId: 'America/New_York',
      beforeDate: CivilDate(2026, 10, 31),
      afterDate: CivilDate(2026, 11, 1),
      deltaSeconds: 90000,
      summary: 'UTC-4 -> UTC-5: +1 CalendarDay = 25h elapsed (90,000s); +86,400s lands at 11:00 EST',
    ),
    DstTimelineScenario(
      id: 'eu_spring',
      label: 'EU/London Spring (Mar 2026)',
      zoneId: 'Europe/London',
      beforeDate: CivilDate(2026, 3, 28),
      afterDate: CivilDate(2026, 3, 29),
      deltaSeconds: 82800,
      summary: 'GMT -> BST: +1 CalendarDay = 23h elapsed (82,800s); +86,400s shifts wall clock +1h',
    ),
  ];
}

class DstTimelineDiagramCard extends StatefulWidget {
  const DstTimelineDiagramCard({super.key});

  @override
  State<DstTimelineDiagramCard> createState() => _DstTimelineDiagramCardState();
}

class _DstTimelineDiagramCardState extends State<DstTimelineDiagramCard> {
  String _selectedId = DstTimelineScenario.presets.first.id;

  @override
  Widget build(BuildContext context) {
    final scenario = DstTimelineScenario.presets.firstWhere((s) => s.id == _selectedId);
    final slot = ChronoMath.supportedZones.firstWhere((z) => z.zoneId == scenario.zoneId);
    final offBefore = ChronoMath.zoneOffsetMinutesForDate(slot, scenario.beforeDate);
    final offAfter = ChronoMath.zoneOffsetMinutesForDate(slot, scenario.afterDate);
    final shiftMin = offAfter - offBefore;
    final exactShiftHours = shiftMin >= 0 ? '+${shiftMin ~/ 60}h wall' : '${shiftMin ~/ 60}h wall';
    final calendarHours = (scenario.deltaSeconds ~/ 3600);
    final scheme = Theme.of(context).colorScheme;

    return Card(
      key: const Key('dst-timeline-diagram'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('CalendarDelta vs. ExactDuration DST Timeline', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            DropdownButton<String>(
              isDense: true,
              isExpanded: true,
              value: _selectedId,
              onChanged: (v) {
                if (v != null) setState(() => _selectedId = v);
              },
              items: DstTimelineScenario.presets
                  .map(
                    (p) => DropdownMenuItem(
                      value: p.id,
                      child: Text(p.label, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 92,
              width: double.infinity,
              child: CustomPaint(
                painter: _DstTimelinePainter(
                  calendarHours: calendarHours,
                  shiftHoursLabel: exactShiftHours,
                  accentColor: scheme.primary,
                  secondaryColor: scheme.secondary,
                  textColor: scheme.onSurface,
                  borderColor: scheme.outline,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(scenario.summary, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _DstTimelinePainter extends CustomPainter {
  const _DstTimelinePainter({
    required this.calendarHours,
    required this.shiftHoursLabel,
    required this.accentColor,
    required this.secondaryColor,
    required this.textColor,
    required this.borderColor,
  });

  final int calendarHours;
  final String shiftHoursLabel;
  final Color accentColor;
  final Color secondaryColor;
  final Color textColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final trackLeft = 128.0;
    final trackRight = size.width - 16.0;
    final trackW = (trackRight - trackLeft).clamp(40.0, 2000.0);

    void drawTrackRow({
      required double y,
      required String label,
      required double fraction,
      required Color barColor,
      required String endBadge,
    }) {
      final tp = TextPainter(
        text: TextSpan(text: label, style: TextStyle(color: textColor, fontSize: 11, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 118);
      tp.paint(canvas, Offset(4, y - tp.height / 2));

      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(trackLeft, y - 10, trackW, 20), const Radius.circular(6)),
        Paint()..color = borderColor.withValues(alpha: 0.22),
      );
      final fillW = (trackW * fraction).clamp(16.0, trackW);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(trackLeft, y - 10, fillW, 20), const Radius.circular(6)),
        Paint()..color = barColor.withValues(alpha: 0.78),
      );

      final bp = TextPainter(
        text: TextSpan(
          text: endBadge,
          style: TextStyle(color: textColor, fontSize: 10.5, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      bp.paint(canvas, Offset(trackLeft + 8, y - bp.height / 2));
    }

    drawTrackRow(
      y: 24,
      label: 'CalendarDelta (+1d)',
      fraction: calendarHours / 26.0,
      barColor: accentColor,
      endBadge: '12:00 -> 12:00 (${calendarHours}h elapsed)',
    );
    drawTrackRow(
      y: 64,
      label: 'ExactDuration (+86400s)',
      fraction: 24.0 / 26.0,
      barColor: secondaryColor,
      endBadge: '24h elapsed (24h, $shiftHoursLabel)',
    );
  }

  @override
  bool shouldRepaint(covariant _DstTimelinePainter old) =>
      old.calendarHours != calendarHours ||
      old.shiftHoursLabel != shiftHoursLabel ||
      old.accentColor != accentColor;
}

class WeekdayDistributionChart extends StatelessWidget {
  const WeekdayDistributionChart({
    super.key,
    required this.counts,
    required this.weekendDays,
  });

  final List<int> counts;
  final Set<int> weekendDays;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      key: const Key('weekday-bar-chart'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Weekday Distribution (Mon–Sun)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
        const SizedBox(height: 6),
        SizedBox(
          height: 112,
          width: double.infinity,
          child: CustomPaint(
            painter: _WeekdayBarPainter(
              counts: counts,
              weekendDays: weekendDays,
              workColor: scheme.primary,
              weekendColor: scheme.secondary,
              textColor: scheme.onSurface,
            ),
          ),
        ),
      ],
    );
  }
}

class _WeekdayBarPainter extends CustomPainter {
  const _WeekdayBarPainter({
    required this.counts,
    required this.weekendDays,
    required this.workColor,
    required this.weekendColor,
    required this.textColor,
  });

  final List<int> counts;
  final Set<int> weekendDays;
  final Color workColor;
  final Color weekendColor;
  final Color textColor;

  static const _labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void paint(Canvas canvas, Size size) {
    if (counts.length != 7) return;
    final maxVal = counts.fold<int>(1, math.max);
    final slotW = size.width / 7.0;
    final chartBottom = size.height - 20.0;
    final maxBarH = (chartBottom - 18.0).clamp(16.0, 200.0);

    for (var i = 0; i < 7; i++) {
      final isWknd = weekendDays.contains(i + 1);
      final barColor = isWknd ? weekendColor : workColor;
      final barW = (slotW * 0.56).clamp(12.0, 44.0);
      final cx = slotW * i + slotW / 2;
      final h = (counts[i] / maxVal) * maxBarH;
      final top = chartBottom - h;

      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(cx - barW / 2, top, barW, h),
          topLeft: const Radius.circular(5),
          topRight: const Radius.circular(5),
        ),
        Paint()..color = barColor.withValues(alpha: 0.85),
      );

      final cp = TextPainter(
        text: TextSpan(text: '${counts[i]}', style: TextStyle(color: textColor, fontSize: 10, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
      )..layout();
      cp.paint(canvas, Offset(cx - cp.width / 2, (top - cp.height - 2).clamp(0.0, chartBottom)));

      final lp = TextPainter(
        text: TextSpan(text: _labels[i], style: TextStyle(color: textColor, fontSize: 10.5)),
        textDirection: TextDirection.ltr,
      )..layout();
      lp.paint(canvas, Offset(cx - lp.width / 2, size.height - 16));
    }
  }

  @override
  bool shouldRepaint(covariant _WeekdayBarPainter old) => old.counts != counts || old.weekendDays != weekendDays;
}

class ChronoMoonDialCard extends StatelessWidget {
  const ChronoMoonDialCard({super.key, required this.date});

  final CivilDate date;

  @override
  Widget build(BuildContext context) {
    final jdn = ChronoMath.toJdn(date);
    final info = ChronoMath.lunarInfo(jdn);
    final scheme = Theme.of(context).colorScheme;
    final cycle = (info.ageDays / 29.530588853).clamp(0.0, 1.0);

    return Card(
      key: const Key('moon-phase-dial-card'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 78,
              height: 78,
              child: CustomPaint(
                painter: _OrbitalDialPainter(
                  cycleFraction: cycle,
                  ringColor: scheme.outline.withValues(alpha: 0.6),
                  dotColor: scheme.primary,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: CustomPaint(
                    painter: MoonPhasePainter(
                      ageDays: info.ageDays,
                      litColor: scheme.brightness == Brightness.dark ? const Color(0xFFFDE68A) : scheme.primary,
                      shadowColor: scheme.brightness == Brightness.dark ? const Color(0xFF0F172A) : const Color(0xFFCBD5E1),
                      borderColor: scheme.outline,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Lunar Synodic Dial (${date.toIso()})', style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('Phase: ${info.phase} · Illumination: ${info.illuminationPct.toStringAsFixed(1)}%'),
                  Text(
                    'Synodic Age: ${info.ageDays.toStringAsFixed(2)} / 29.53 days',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrbitalDialPainter extends CustomPainter {
  const _OrbitalDialPainter({
    required this.cycleFraction,
    required this.ringColor,
    required this.dotColor,
  });

  final double cycleFraction;
  final Color ringColor;
  final Color dotColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;
    if (radius <= 0) return;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    final angle = -math.pi / 2 + cycleFraction * 2 * math.pi;
    final pos = Offset(center.dx + radius * math.cos(angle), center.dy + radius * math.sin(angle));
    canvas.drawCircle(pos, 4.5, Paint()..color = dotColor);
  }

  @override
  bool shouldRepaint(covariant _OrbitalDialPainter old) => old.cycleFraction != cycleFraction;
}
