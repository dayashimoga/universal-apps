import 'package:flutter/material.dart';
import '../../core/date_math.dart';

class WorldTimezoneHeatmapCard extends StatelessWidget {
  const WorldTimezoneHeatmapCard({
    super.key,
    required this.selectedDate,
    required this.selectedUtcHour,
    required this.onSelectUtcHour,
  });

  final CivilDate selectedDate;
  final int selectedUtcHour;
  final ValueChanged<int> onSelectUtcHour;

  static bool _isBusinessHour(int localHour) => localHour >= 9 && localHour <= 17;
  static bool _isShoulderHour(int localHour) =>
      (localHour >= 7 && localHour < 9) || (localHour >= 18 && localHour <= 20);

  @override
  Widget build(BuildContext context) {
    const zones = ChronoMath.supportedZones;
    final overlapCounts = List<int>.generate(24, (utcH) {
      var count = 0;
      for (final z in zones) {
        final offsetMin = ChronoMath.zoneOffsetMinutesForDate(z, selectedDate);
        final localHr = (((utcH * 60 + offsetMin) ~/ 60) % 24 + 24) % 24;
        if (_isBusinessHour(localHr)) count += 1;
      }
      return count;
    });
    final maxOverlap = overlapCounts.reduce((a, b) => a > b ? a : b);
    final goldenHour = overlapCounts.indexWhere((c) => c == maxOverlap);
    final scheme = Theme.of(context).colorScheme;

    return Card(
      key: const Key('tz-overlap-heatmap'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('24h Multi-Timezone Overlap Heatmap', style: TextStyle(fontWeight: FontWeight.bold)),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    'Golden Hour: ${goldenHour.toString().padLeft(2, '0')}:00 UTC ($maxOverlap/${zones.length} cities 09–17h)',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 94, child: Text('City / UTC', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700))),
                      for (var h = 0; h < 24; h++)
                        InkWell(
                          onTap: () => onSelectUtcHour(h),
                          child: Container(
                            width: 24,
                            height: 22,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: h == selectedUtcHour ? scheme.primary : null,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              h.toString().padLeft(2, '0'),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: h == selectedUtcHour ? FontWeight.bold : FontWeight.w500,
                                color: h == selectedUtcHour ? scheme.onPrimary : null,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  for (final z in zones)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 94,
                            child: Text(
                              z.label,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ),
                          for (var utcH = 0; utcH < 24; utcH++)
                            Builder(
                              builder: (_) {
                                final offsetMin = ChronoMath.zoneOffsetMinutesForDate(z, selectedDate);
                                final localHr = (((utcH * 60 + offsetMin) ~/ 60) % 24 + 24) % 24;
                                final isBiz = _isBusinessHour(localHr);
                                final isGolden = isBiz && overlapCounts[utcH] >= 4;
                                final isShoulder = !isBiz && _isShoulderHour(localHr);
                                final bg = isGolden
                                    ? const Color(0xFF10B981).withValues(alpha: 0.72)
                                    : isBiz
                                        ? scheme.primary.withValues(alpha: 0.36)
                                        : isShoulder
                                            ? const Color(0xFFF59E0B).withValues(alpha: 0.22)
                                            : scheme.outline.withValues(alpha: 0.10);
                                final selectedCol = utcH == selectedUtcHour;
                                return InkWell(
                                  onTap: () => onSelectUtcHour(utcH),
                                  child: Container(
                                    width: 24,
                                    height: 20,
                                    margin: const EdgeInsets.symmetric(horizontal: 1),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: bg,
                                      borderRadius: BorderRadius.circular(3),
                                      border: selectedCol
                                          ? Border.all(color: scheme.primary, width: 1.4)
                                          : null,
                                    ),
                                    child: Text(
                                      '$localHr',
                                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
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
