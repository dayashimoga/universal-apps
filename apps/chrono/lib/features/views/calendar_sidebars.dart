import 'package:flutter/material.dart';
import '../../core/date_math.dart';
import '../../core/holiday_packs.dart';
import '../../data/chrono_repository.dart';
import 'moon_phase_painter.dart';

class CalendarLeftSidebar extends StatelessWidget {
  const CalendarLeftSidebar({
    super.key,
    required this.selectedDate,
    required this.firstDayOfWeek,
    required this.repository,
    required this.enabledCategories,
    required this.onSelectDate,
    required this.onToggleCategory,
    required this.onToggleHolidayPack,
  });

  final CivilDate selectedDate;
  final int firstDayOfWeek;
  final ChronoRepository repository;
  final Set<String> enabledCategories;
  final ValueChanged<CivilDate> onSelectDate;
  final ValueChanged<String> onToggleCategory;
  final ValueChanged<String> onToggleHolidayPack;

  @override
  Widget build(BuildContext context) {
    final upcoming = repository.allEntries
        .where((e) =>
            !e.completed &&
            (e.kind == EntryKind.deadline || e.kind == EntryKind.milestone) &&
            enabledCategories.contains(e.category))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final enabledPacks = repository.loadEnabledHolidayPacks();

    return Card(
      key: const Key('calendar-left-sidebar'),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: ListView(
          children: [
            _buildMiniMonthHeader(context),
            const SizedBox(height: 6),
            _buildMiniMonthGrid(context),
            const Divider(height: 18),
            const Text('Calendars', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ChronoCategories.catalog.map((cat) {
                final active = enabledCategories.contains(cat.id);
                return FilterChip(
                  visualDensity: VisualDensity.compact,
                  selected: active,
                  avatar: CircleAvatar(backgroundColor: Color(cat.colorValue), radius: 5),
                  label: Text(cat.label, style: const TextStyle(fontSize: 11)),
                  onSelected: (_) => onToggleCategory(cat.id),
                );
              }).toList(),
            ),
            const Divider(height: 18),
            const Text('Holiday Packs', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: ChronoHolidayPacks.catalog.map((pack) {
                return FilterChip(
                  visualDensity: VisualDensity.compact,
                  selected: enabledPacks.contains(pack.id),
                  label: Text(pack.id, style: const TextStyle(fontSize: 11)),
                  onSelected: (_) => onToggleHolidayPack(pack.id),
                );
              }).toList(),
            ),
            const Divider(height: 18),
            const Text('Upcoming Deadlines', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 6),
            if (upcoming.isEmpty)
              Text('No open deadlines.', style: Theme.of(context).textTheme.bodySmall)
            else
              ...upcoming.take(5).map((e) {
                final color = Color(ChronoCategories.byId(e.category).colorValue);
                return InkWell(
                  onTap: () => onSelectDate(e.date),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        CircleAvatar(backgroundColor: color, radius: 4),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            e.title,
                            style: const TextStyle(fontSize: 11.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          e.date.toIso().substring(5),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10.5),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniMonthHeader(BuildContext context) {
    return Row(
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
          onPressed: () => onSelectDate(
            ChronoMath.addCalendarDelta(selectedDate, const CalendarDelta(months: -1)),
          ),
          icon: const Icon(Icons.chevron_left, size: 18),
        ),
        Expanded(
          child: Center(
            child: Text(
              '${ChronoMath.monthName(selectedDate.month).substring(0, 3)} ${selectedDate.year}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
          onPressed: () => onSelectDate(
            ChronoMath.addCalendarDelta(selectedDate, const CalendarDelta(months: 1)),
          ),
          icon: const Icon(Icons.chevron_right, size: 18),
        ),
      ],
    );
  }

  Widget _buildMiniMonthGrid(BuildContext context) {
    final first = CivilDate(selectedDate.year, selectedDate.month, 1);
    final lead = (ChronoMath.isoWeekday(first) - firstDayOfWeek + 7) % 7;
    final daysInM = ChronoMath.daysInMonth(selectedDate.year, selectedDate.month);
    final rows = ((lead + daysInM) / 7).ceil();
    final accent = Theme.of(context).colorScheme.primary;

    return Column(
      children: [
        Row(
          children: List.generate(7, (i) {
            final iso = ((firstDayOfWeek - 1 + i) % 7) + 1;
            return Expanded(
              child: Center(
                child: Text(
                  ChronoMath.weekdayShort(iso).substring(0, 1),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 2),
        for (var r = 0; r < rows; r++)
          Row(
            children: List.generate(7, (c) {
              final dayNum = r * 7 + c - lead + 1;
              if (dayNum < 1 || dayNum > daysInM) {
                return const Expanded(child: SizedBox(height: 22));
              }
              final d = CivilDate(selectedDate.year, selectedDate.month, dayNum);
              final isSelected = d == selectedDate;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => onSelectDate(d),
                  child: Container(
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? accent : null,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$dayNum',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected ? Theme.of(context).colorScheme.onPrimary : null,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
      ],
    );
  }
}

class CalendarDayInspector extends StatelessWidget {
  const CalendarDayInspector({
    super.key,
    required this.selectedDate,
    required this.entries,
    required this.onAddEntryForDay,
    required this.onEditEntry,
    required this.onToggleComplete,
  });

  final CivilDate selectedDate;
  final List<ChronoEntry> entries;
  final VoidCallback onAddEntryForDay;
  final void Function(ChronoEntry entry, CivilDate occ) onEditEntry;
  final ValueChanged<String> onToggleComplete;

  @override
  Widget build(BuildContext context) {
    final dow = ChronoMath.weekdayShort(ChronoMath.isoWeekday(selectedDate));
    final isoText = ChronoMath.formatAltCalendar(selectedDate, AltCalendarKind.iso8601);
    final julText = ChronoMath.formatAltCalendar(selectedDate, AltCalendarKind.julian);
    final hijriText = ChronoMath.formatAltCalendar(selectedDate, AltCalendarKind.islamicTabular);
    final hebrewText = ChronoMath.formatAltCalendar(selectedDate, AltCalendarKind.hebrew);

    return Card(
      key: const Key('calendar-day-inspector'),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: ListView(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$dow · ${ChronoMath.monthName(selectedDate.month)} ${selectedDate.day}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                      ),
                      Text(selectedDate.toIso(), style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Add on ${selectedDate.toIso()}',
                  onPressed: onAddEntryForDay,
                  icon: const Icon(Icons.add_circle_outline, size: 20),
                ),
              ],
            ),
            const Divider(height: 16),
            ChronoMoonPhaseBadge(date: selectedDate),
            const Divider(height: 16),
            const Text('Multi-Calendar Coordinates', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: [
                Chip(visualDensity: VisualDensity.compact, label: Text('ISO $isoText', style: const TextStyle(fontSize: 10.5))),
                Chip(visualDensity: VisualDensity.compact, label: Text(julText, style: const TextStyle(fontSize: 10.5))),
                Chip(visualDensity: VisualDensity.compact, label: Text(hijriText, style: const TextStyle(fontSize: 10.5))),
                Chip(visualDensity: VisualDensity.compact, label: Text(hebrewText, style: const TextStyle(fontSize: 10.5))),
              ],
            ),
            const Divider(height: 16),
            Text(
              'Day Agenda (${entries.length})',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
            const SizedBox(height: 6),
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Free day — click + to schedule.', style: Theme.of(context).textTheme.bodySmall),
              )
            else
              ...entries.map((e) {
                final color = Color(ChronoCategories.byId(e.category).colorValue);
                final timeLabel = e.allDay
                    ? 'All day'
                    : '${e.hour.toString().padLeft(2, '0')}:${e.minute.toString().padLeft(2, '0')}';
                return Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: e.isVirtualHoliday
                        ? CircleAvatar(backgroundColor: color, radius: 6)
                        : Checkbox(
                            value: e.completed,
                            onChanged: (_) => onToggleComplete(e.id),
                          ),
                    title: Text(
                      e.title,
                      style: TextStyle(
                        fontSize: 12,
                        decoration: e.completed ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    subtitle: Text(
                      '$timeLabel${e.location.isNotEmpty ? ' · ${e.location}' : ''}',
                      style: const TextStyle(fontSize: 10.5),
                    ),
                    trailing: CircleAvatar(backgroundColor: color, radius: 4),
                    onTap: e.isVirtualHoliday ? null : () => onEditEntry(e, selectedDate),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
