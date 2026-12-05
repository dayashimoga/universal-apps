import 'package:flutter/material.dart';
import '../../core/date_math.dart';
import 'intelligence_charts.dart';

class IntelligenceAndCalcView extends StatefulWidget {
  const IntelligenceAndCalcView({
    super.key,
    required this.weekendDays,
    this.holidays = const {},
  });

  final Set<int> weekendDays;
  final Set<CivilDate> holidays;

  @override
  State<IntelligenceAndCalcView> createState() => _IntelligenceAndCalcViewState();
}

class _IntelligenceAndCalcViewState extends State<IntelligenceAndCalcView> {
  final _startCtrl = TextEditingController(text: '2024-02-29');
  final _endCtrl = TextEditingController(text: '2026-12-04');
  final _deltaYearsCtrl = TextEditingController(text: '1');
  final _deltaMonthsCtrl = TextEditingController(text: '0');
  final _deltaDaysCtrl = TextEditingController(text: '0');
  final _patternYearCtrl = TextEditingController(text: '2026');

  bool _inclusive = false;
  MonthEndPolicy _mePolicy = MonthEndPolicy.clamp;
  Feb29Policy _feb29Policy = Feb29Policy.clampFeb28;

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    _deltaYearsCtrl.dispose();
    _deltaMonthsCtrl.dispose();
    _deltaDaysCtrl.dispose();
    _patternYearCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d1 = CivilDate.tryParseIso(_startCtrl.text);
    final d2 = CivilDate.tryParseIso(_endCtrl.text);
    final diff = (d1 != null && d2 != null)
        ? ChronoMath.diffDates(
            d1,
            d2,
            inclusive: _inclusive,
            weekendDays: widget.weekendDays,
            holidays: widget.holidays,
          )
        : null;

    String offsetOutput;
    String? offsetError;
    if (d1 == null) {
      offsetError = 'Invalid start date format (expected YYYY-MM-DD)';
      offsetOutput = '—';
    } else {
      try {
        final out = ChronoMath.addCalendarDelta(
          d1,
          CalendarDelta(
            years: int.tryParse(_deltaYearsCtrl.text) ?? 0,
            months: int.tryParse(_deltaMonthsCtrl.text) ?? 0,
            days: int.tryParse(_deltaDaysCtrl.text) ?? 0,
          ),
          mePolicy: _mePolicy,
          feb29Policy: _feb29Policy,
        );
        offsetOutput = '${out.toIso()} (${ChronoMath.weekdayShort(ChronoMath.isoWeekday(out))})';
      } catch (err) {
        offsetError = err.toString();
        offsetOutput = 'Policy Error';
      }
    }

    final patYear = (int.tryParse(_patternYearCtrl.text) ?? 2026).clamp(-9999, 9999);
    final fri13s = ChronoMath.findFridayThe13ths(patYear, patYear);
    final matchingYears = ChronoMath.findMatchingYears(patYear, patYear - 28, patYear + 28);
    final weekdayDist = (d1 != null && d2 != null) ? ChronoMath.weekdayDistribution(d1, d2) : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Date Comparison, Diff & Business Days', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: 160,
                        child: TextField(
                          controller: _startCtrl,
                          decoration: const InputDecoration(labelText: 'Date A (YYYY-MM-DD)', border: OutlineInputBorder()),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      SizedBox(
                        width: 160,
                        child: TextField(
                          controller: _endCtrl,
                          decoration: const InputDecoration(labelText: 'Date B (YYYY-MM-DD)', border: OutlineInputBorder()),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      FilterChip(
                        selected: _inclusive,
                        label: const Text('Inclusive End Date'),
                        onSelected: (v) => setState(() => _inclusive = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (diff != null)
                    Text(
                      'Exact Days: ${diff.exactDays} | Inclusive: ${diff.inclusiveDays} | '
                      'Compound: ${diff.years}y ${diff.months}m ${diff.days}d | '
                      'Business Days: ${diff.businessDays}',
                    )
                  else
                    const Text('Enter valid Gregorian dates to compute breakdown.', style: TextStyle(color: Colors.amber)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Strict CalendarDelta + Month-End & Feb 29 Policies', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: _deltaYearsCtrl,
                          decoration: const InputDecoration(labelText: 'Years', border: OutlineInputBorder()),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: _deltaMonthsCtrl,
                          decoration: const InputDecoration(labelText: 'Months', border: OutlineInputBorder()),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: _deltaDaysCtrl,
                          decoration: const InputDecoration(labelText: 'Days', border: OutlineInputBorder()),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 260),
                        child: DropdownButton<MonthEndPolicy>(
                          isExpanded: true,
                          value: _mePolicy,
                          onChanged: (v) => setState(() => _mePolicy = v ?? _mePolicy),
                          items: MonthEndPolicy.values
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p,
                                  child: Text('MonthEnd: ${p.name}', overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: DropdownButton<Feb29Policy>(
                          isExpanded: true,
                          value: _feb29Policy,
                          onChanged: (v) => setState(() => _feb29Policy = v ?? _feb29Policy),
                          items: Feb29Policy.values
                              .map(
                                (p) => DropdownMenuItem(
                                  value: p,
                                  child: Text('Feb29: ${p.name}', overflow: TextOverflow.ellipsis),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text('Result: $offsetOutput', style: const TextStyle(fontWeight: FontWeight.w600)),
                  if (offsetError != null)
                    Text(offsetError, style: const TextStyle(color: Colors.redAccent)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Date Intelligence & Pattern Discovery', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 140,
                    child: TextField(
                      controller: _patternYearCtrl,
                      decoration: const InputDecoration(labelText: 'Inspect Year', border: OutlineInputBorder()),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text('Friday the 13ths in $patYear: ${fri13s.map((d) => d.toIso()).join(", ")}'),
                  Text('Matching Calendar Years (±28y): ${matchingYears.join(", ")}'),
                  if (weekdayDist != null) ...[
                    const SizedBox(height: 8),
                    WeekdayDistributionChart(counts: weekdayDist, weekendDays: widget.weekendDays),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          const DstTimelineDiagramCard(),
          const SizedBox(height: 10),
          ChronoMoonDialCard(date: d2 ?? d1 ?? CivilDate(patYear, 12, 4)),
        ],
      ),
    );
  }
}
