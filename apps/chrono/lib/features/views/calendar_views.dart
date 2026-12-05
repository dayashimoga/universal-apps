import 'package:flutter/material.dart';
import '../../core/date_math.dart';
import '../../data/chrono_repository.dart';

enum CalendarViewMode {
  day,
  week,
  workweek,
  month,
  quarter,
  year,
  multiYear,
  agenda,
  timeline,
}

class CalendarWorkspaceView extends StatelessWidget {
  const CalendarWorkspaceView({
    super.key,
    required this.selectedDate,
    required this.viewMode,
    required this.altCalendar,
    required this.weekendDays,
    required this.firstDayOfWeek,
    required this.searchQuery,
    required this.repository,
    required this.onSelectDate,
    required this.onChangeViewMode,
    required this.onChangeAltCalendar,
    required this.onSearchChanged,
    required this.onToggleComplete,
    required this.onAddQuickEntry,
  });

  final CivilDate selectedDate;
  final CalendarViewMode viewMode;
  final AltCalendarKind altCalendar;
  final Set<int> weekendDays;
  final int firstDayOfWeek;
  final String searchQuery;
  final ChronoRepository repository;
  final ValueChanged<CivilDate> onSelectDate;
  final ValueChanged<CalendarViewMode> onChangeViewMode;
  final ValueChanged<AltCalendarKind> onChangeAltCalendar;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onToggleComplete;
  final VoidCallback onAddQuickEntry;

  @override
  Widget build(BuildContext context) {
    final iso = ChronoMath.toIsoWeek(selectedDate);
    final altText = ChronoMath.formatAltCalendar(selectedDate, altCalendar);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildToolbar(context, iso, altText),
        const SizedBox(height: 8),
        Expanded(child: _buildActiveView(context)),
      ],
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    ({int isoYear, int isoWeek, int isoWeekday}) iso,
    String altText,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton(
              tooltip: 'Previous period',
              onPressed: () => onSelectDate(_stepPeriod(-1)),
              icon: const Icon(Icons.chevron_left),
            ),
            Text(
              '${ChronoMath.monthName(selectedDate.month)} ${selectedDate.day}, ${selectedDate.year} '
              '(ISO ${iso.isoYear}-W${iso.isoWeek.toString().padLeft(2, '0')})',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            IconButton(
              tooltip: 'Next period',
              onPressed: () => onSelectDate(_stepPeriod(1)),
              icon: const Icon(Icons.chevron_right),
            ),
            OutlinedButton(
              onPressed: () => _openJumpDialog(context),
              child: const Text('Jump Any Year'),
            ),
            FilledButton.icon(
              onPressed: onAddQuickEntry,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('New Event'),
            ),
            DropdownButton<CalendarViewMode>(
              value: viewMode,
              onChanged: (v) {
                if (v != null) onChangeViewMode(v);
              },
              items: CalendarViewMode.values
                  .map((m) => DropdownMenuItem(value: m, child: Text('View: ${m.name}')))
                  .toList(),
            ),
            DropdownButton<AltCalendarKind>(
              value: altCalendar,
              onChanged: (v) {
                if (v != null) onChangeAltCalendar(v);
              },
              items: AltCalendarKind.values
                  .map((c) => DropdownMenuItem(value: c, child: Text('Cal: ${c.name}')))
                  .toList(),
            ),
            Chip(label: Text(altText)),
            SizedBox(
              width: 210,
              child: TextField(
                decoration: const InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.search, size: 18),
                  hintText: 'Search events/tasks...',
                  border: OutlineInputBorder(),
                ),
                onChanged: onSearchChanged,
              ),
            ),
          ],
        ),
      ),
    );
  }

  CivilDate _stepPeriod(int dir) {
    switch (viewMode) {
      case CalendarViewMode.day:
        return ChronoMath.addCalendarDelta(selectedDate, CalendarDelta(days: dir));
      case CalendarViewMode.week:
      case CalendarViewMode.workweek:
        return ChronoMath.addCalendarDelta(selectedDate, CalendarDelta(days: 7 * dir));
      case CalendarViewMode.month:
      case CalendarViewMode.agenda:
      case CalendarViewMode.timeline:
        return ChronoMath.addCalendarDelta(selectedDate, CalendarDelta(months: dir));
      case CalendarViewMode.quarter:
        return ChronoMath.addCalendarDelta(selectedDate, CalendarDelta(months: 3 * dir));
      case CalendarViewMode.year:
        return ChronoMath.addCalendarDelta(selectedDate, CalendarDelta(years: dir));
      case CalendarViewMode.multiYear:
        return ChronoMath.addCalendarDelta(selectedDate, CalendarDelta(years: 4 * dir));
    }
  }

  Future<void> _openJumpDialog(BuildContext context) async {
    final ctrl = TextEditingController(text: selectedDate.toIso());
    final picked = await showDialog<CivilDate>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Jump to Any Date (-9999 to +9999)'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'YYYY-MM-DD (e.g. -0044-03-15 or 2099-01-01)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, CivilDate.tryParseIso(ctrl.text)),
            child: const Text('Go'),
          ),
        ],
      ),
    );
    if (picked != null) onSelectDate(picked);
  }

  Widget _buildActiveView(BuildContext context) {
    switch (viewMode) {
      case CalendarViewMode.day:
        return _buildDayView();
      case CalendarViewMode.week:
        return _buildWeekView(workweekOnly: false);
      case CalendarViewMode.workweek:
        return _buildWeekView(workweekOnly: true);
      case CalendarViewMode.month:
        return _buildMonthGrid(selectedDate.year, selectedDate.month);
      case CalendarViewMode.quarter:
        return _buildQuarterView();
      case CalendarViewMode.year:
        return _buildYearView(selectedDate.year);
      case CalendarViewMode.multiYear:
        return _buildMultiYearView();
      case CalendarViewMode.agenda:
        return _buildAgendaView();
      case CalendarViewMode.timeline:
        return _buildTimelineView();
    }
  }

  Widget _buildDayView() {
    final dayEntries = repository.entriesForDate(selectedDate);
    return ListView.builder(
      itemCount: 14,
      itemBuilder: (_, idx) {
        final hr = idx + 7;
        final matches = dayEntries.where((e) => e.hour == hr).toList();
        return ListTile(
          dense: true,
          leading: Text('${hr.toString().padLeft(2, '0')}:00'),
          title: matches.isEmpty
              ? const Text('—', style: TextStyle(color: Colors.grey))
              : Wrap(
                  spacing: 6,
                  children: matches
                      .map((e) => Chip(label: Text('${e.title} (${e.kind.name})')))
                      .toList(),
                ),
        );
      },
    );
  }

  Widget _buildWeekView({required bool workweekOnly}) {
    final dow = ChronoMath.isoWeekday(selectedDate);
    final offset = (dow - firstDayOfWeek + 7) % 7;
    final weekStart = ChronoMath.addCalendarDelta(selectedDate, CalendarDelta(days: -offset));
    final days = [
      for (var i = 0; i < 7; i++) ChronoMath.addCalendarDelta(weekStart, CalendarDelta(days: i)),
    ].where((d) => !workweekOnly || !weekendDays.contains(ChronoMath.isoWeekday(d))).toList();

    return Row(
      children: days.map((d) {
        final entries = repository.entriesForDate(d);
        final selected = d == selectedDate;
        return Expanded(
          child: InkWell(
            onTap: () => onSelectDate(d),
            child: Card(
              shape: RoundedRectangleBorder(
                side: BorderSide(
                  color: selected ? const Color(0xFF2DD4BF) : Colors.transparent,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${ChronoMath.weekdayShort(ChronoMath.isoWeekday(d))} ${d.day}'),
                    const Divider(),
                    ...entries.map((e) => Text('• ${e.title}', maxLines: 2)),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMonthGrid(int year, int month, {bool compact = false}) {
    final first = CivilDate(year, month, 1);
    final lead = (ChronoMath.isoWeekday(first) - firstDayOfWeek + 7) % 7;
    final daysInM = ChronoMath.daysInMonth(year, month);
    final cells = lead + daysInM;
    final rows = (cells / 7).ceil();

    return Column(
      children: [
        if (!compact)
          Row(
            children: List.generate(7, (i) {
              final iso = ((firstDayOfWeek - 1 + i) % 7) + 1;
              return Expanded(
                child: Center(
                  child: Text(
                    ChronoMath.weekdayShort(iso),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              );
            }),
          ),
        Expanded(
          child: GridView.builder(
            itemCount: rows * 7,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 1.35,
            ),
            itemBuilder: (_, idx) {
              final dayNum = idx - lead + 1;
              if (dayNum < 1 || dayNum > daysInM) return const SizedBox.shrink();
              final d = CivilDate(year, month, dayNum);
              final isWknd = weekendDays.contains(ChronoMath.isoWeekday(d));
              final items = compact ? const <ChronoEntry>[] : repository.entriesForDate(d);
              return InkWell(
                onTap: () => onSelectDate(d),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: d == selectedDate ? const Color(0xFF2DD4BF) : Colors.grey.withAlpha(60),
                    ),
                    color: isWknd ? Colors.grey.withAlpha(24) : null,
                  ),
                  child: compact
                      ? Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('$dayNum', style: const TextStyle(fontSize: 10)),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('$dayNum', style: const TextStyle(fontSize: 13)),
                            if (items.isNotEmpty)
                              Text(
                                '${items.length} item(s)',
                                style: const TextStyle(fontSize: 10, color: Color(0xFF38BDF8)),
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuarterView() {
    final qStartMonth = ((selectedDate.month - 1) ~/ 3) * 3 + 1;
    return Row(
      children: [
        for (var m = qStartMonth; m < qStartMonth + 3; m++)
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  children: [
                    Text('${ChronoMath.monthName(m)} ${selectedDate.year}'),
                    Expanded(child: _buildMonthGrid(selectedDate.year, m, compact: true)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildYearView(int year) {
    return GridView.builder(
      itemCount: 12,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        childAspectRatio: 1.5,
      ),
      itemBuilder: (_, idx) {
        final m = idx + 1;
        return InkWell(
          onTap: () {
            onSelectDate(CivilDate(year, m, 1));
            onChangeViewMode(CalendarViewMode.month);
          },
          child: Card(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(ChronoMath.monthName(m), style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${ChronoMath.daysInMonth(year, m)} days'),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMultiYearView() {
    return GridView.builder(
      itemCount: 4,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        childAspectRatio: 2.0,
      ),
      itemBuilder: (_, idx) {
        final y = selectedDate.year + idx;
        final leap = ChronoMath.isLeapYear(y);
        final fri13 = ChronoMath.findFridayThe13ths(y, y).length;
        return InkWell(
          onTap: () {
            onSelectDate(CivilDate(y, 1, 1));
            onChangeViewMode(CalendarViewMode.year);
          },
          child: Card(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Year $y', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  Text(leap ? 'Leap Year (366 days)' : 'Common Year (365 days)'),
                  Text('Friday the 13ths: $fri13'),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAgendaView() {
    final items = repository.searchEntries(searchQuery);
    if (items.isEmpty) {
      return const Center(child: Text('No events or tasks match your search.'));
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final e = items[idx];
        return ListTile(
          leading: Checkbox(
            value: e.completed,
            onChanged: (_) => onToggleComplete(e.id),
          ),
          title: Text(e.title),
          subtitle: Text(
            '${e.date.toIso()} · ${e.kind.name}'
            '${e.rrule != null ? ' · ${e.rrule}' : ''}'
            '${e.exdates.isNotEmpty ? ' · -${e.exdates.length} exdate' : ''}'
            '${e.rdates.isNotEmpty ? ' · +${e.rdates.length} rdate' : ''}',
          ),
          onTap: () => onSelectDate(e.date),
        );
      },
    );
  }

  Widget _buildTimelineView() {
    const milestones = [
      ('1582-10-15', 'Gregorian Calendar Reform'),
      ('1752-09-14', 'British Gregorian Adoption'),
      ('1970-01-01', 'Unix Epoch'),
      ('1972-01-01', 'UTC Leap Second Era Begins'),
      ('2000-02-29', '400-Year Leap Century Exception'),
    ];
    final items = repository.allEntries.where((e) => e.kind == EntryKind.milestone).toList();
    return ListView(
      children: [
        const ListTile(title: Text('Verified Historical & Astronomical Milestones')),
        ...milestones.map((m) => ListTile(leading: const Icon(Icons.flag), title: Text(m.$2), subtitle: Text(m.$1))),
        const Divider(),
        const ListTile(title: Text('Workspace Milestones')),
        ...items.map((e) => ListTile(leading: const Icon(Icons.star), title: Text(e.title), subtitle: Text(e.date.toIso()))),
      ],
    );
  }
}
