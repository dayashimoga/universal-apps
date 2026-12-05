import 'package:flutter/material.dart';
import '../../core/date_math.dart';
import '../../core/nl_parser.dart';
import '../../data/chrono_repository.dart';
import 'calendar_sidebars.dart';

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

class CalendarWorkspaceView extends StatefulWidget {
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
    this.onAddAtHour,
    this.onEditEntry,
    this.onQuickNaturalAdd,
    this.onRepositoryUpdated,
    this.clock,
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
  final ValueChanged<int>? onAddAtHour;
  final void Function(ChronoEntry entry, CivilDate occurrenceDate)? onEditEntry;
  final ValueChanged<String>? onQuickNaturalAdd;
  final VoidCallback? onRepositoryUpdated;
  final DateTime Function()? clock;

  @override
  State<CalendarWorkspaceView> createState() => _CalendarWorkspaceViewState();
}

class _CalendarWorkspaceViewState extends State<CalendarWorkspaceView> {
  final _nlCtrl = TextEditingController();
  final Set<String> _enabledCategories = {
    for (final c in ChronoCategories.catalog) c.id,
  };
  bool? _showLeftOverride;
  bool? _showRightOverride;
  String? _narrowPanel; // 'left' | 'right' on compact/mobile widths

  @override
  void dispose() {
    _nlCtrl.dispose();
    super.dispose();
  }

  void _submitNaturalAdd() {
    final text = _nlCtrl.text.trim();
    if (text.isEmpty) return;
    widget.onQuickNaturalAdd?.call(text);
    _nlCtrl.clear();
    setState(() {});
  }

  List<ChronoEntry> _filteredEntriesForDate(CivilDate d) {
    return widget.repository
        .entriesForDate(d)
        .where((e) => _enabledCategories.contains(e.category))
        .toList();
  }

  void _toggleCategory(String catId) {
    setState(() {
      if (_enabledCategories.contains(catId)) {
        if (_enabledCategories.length > 1) _enabledCategories.remove(catId);
      } else {
        _enabledCategories.add(catId);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final iso = ChronoMath.toIsoWeek(widget.selectedDate);
    final altText = ChronoMath.formatAltCalendar(widget.selectedDate, widget.altCalendar);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 1080;
        final isTabletOrWide = width >= 880;
        final showLeft = isDesktop ? (_showLeftOverride ?? true) : (_showLeftOverride ?? false);
        final showRight = isDesktop ? (_showRightOverride ?? true) : (_showRightOverride ?? false);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildToolbar(context, iso, altText, isDesktop: isDesktop, isCompact: width < 640),
            const SizedBox(height: 8),
            Expanded(
              child: isTabletOrWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (showLeft) ...[
                          SizedBox(
                            width: 224,
                            child: CalendarLeftSidebar(
                              selectedDate: widget.selectedDate,
                              firstDayOfWeek: widget.firstDayOfWeek,
                              repository: widget.repository,
                              enabledCategories: _enabledCategories,
                              onSelectDate: widget.onSelectDate,
                              onToggleCategory: _toggleCategory,
                              onToggleHolidayPack: (p) {
                                widget.repository.toggleHolidayPack(p);
                                widget.onRepositoryUpdated?.call();
                                setState(() {});
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(child: _buildActiveView(context)),
                        if (showRight) ...[
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 248,
                            child: CalendarDayInspector(
                              selectedDate: widget.selectedDate,
                              entries: _filteredEntriesForDate(widget.selectedDate),
                              onAddEntryForDay: widget.onAddQuickEntry,
                              onEditEntry: (e, d) => widget.onEditEntry?.call(e, d),
                              onToggleComplete: widget.onToggleComplete,
                            ),
                          ),
                        ],
                      ],
                    )
                  : _narrowPanel == 'left'
                      ? CalendarLeftSidebar(
                          selectedDate: widget.selectedDate,
                          firstDayOfWeek: widget.firstDayOfWeek,
                          repository: widget.repository,
                          enabledCategories: _enabledCategories,
                          onSelectDate: (d) {
                            widget.onSelectDate(d);
                            setState(() => _narrowPanel = null);
                          },
                          onToggleCategory: _toggleCategory,
                          onToggleHolidayPack: (p) {
                            widget.repository.toggleHolidayPack(p);
                            widget.onRepositoryUpdated?.call();
                            setState(() {});
                          },
                        )
                      : _narrowPanel == 'right'
                          ? CalendarDayInspector(
                              selectedDate: widget.selectedDate,
                              entries: _filteredEntriesForDate(widget.selectedDate),
                              onAddEntryForDay: widget.onAddQuickEntry,
                              onEditEntry: (e, d) => widget.onEditEntry?.call(e, d),
                              onToggleComplete: widget.onToggleComplete,
                            )
                          : _buildActiveView(context),
            ),
          ],
        );
      },
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    ({int isoYear, int isoWeek, int isoWeekday}) iso,
    String altText, {
    required bool isDesktop,
    required bool isCompact,
  }) {
    final nlText = _nlCtrl.text.trim();
    final nlPreview = nlText.isEmpty ? null : ChronoNlParser.parse(nlText, anchor: widget.selectedDate);

    return Card(
      child: Padding(
        padding: EdgeInsets.all(isCompact ? 6 : 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                IconButton(
                  key: const Key('toggle-left-sidebar'),
                  tooltip: 'Calendars & Mini-Month',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    setState(() {
                      if (MediaQuery.of(context).size.width >= 880) {
                        _showLeftOverride = !(isDesktop ? (_showLeftOverride ?? true) : (_showLeftOverride ?? false));
                      } else {
                        _narrowPanel = _narrowPanel == 'left' ? null : 'left';
                      }
                    });
                  },
                  icon: const Icon(Icons.view_sidebar_outlined, size: 18),
                ),
                IconButton(
                  tooltip: 'Previous period',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onSelectDate(_stepPeriod(-1)),
                  icon: const Icon(Icons.chevron_left, size: 20),
                ),
                Text(
                  '${ChronoMath.monthName(widget.selectedDate.month)} ${widget.selectedDate.day}, ${widget.selectedDate.year} '
                  '(ISO ${iso.isoYear}-W${iso.isoWeek.toString().padLeft(2, '0')})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                IconButton(
                  tooltip: 'Next period',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onSelectDate(_stepPeriod(1)),
                  icon: const Icon(Icons.chevron_right, size: 20),
                ),
                OutlinedButton(
                  onPressed: () => _openJumpDialog(context),
                  child: const Text('Jump Any Year'),
                ),
                FilledButton.icon(
                  onPressed: widget.onAddQuickEntry,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('New Event'),
                ),
                DropdownButton<CalendarViewMode>(
                  value: widget.viewMode,
                  isDense: true,
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => _narrowPanel = null);
                      widget.onChangeViewMode(v);
                    }
                  },
                  items: CalendarViewMode.values
                      .map((m) => DropdownMenuItem(value: m, child: Text('View: ${m.name}')))
                      .toList(),
                ),
                DropdownButton<AltCalendarKind>(
                  value: widget.altCalendar,
                  isDense: true,
                  onChanged: (v) {
                    if (v != null) widget.onChangeAltCalendar(v);
                  },
                  items: AltCalendarKind.values
                      .map((c) => DropdownMenuItem(value: c, child: Text('Cal: ${c.name}')))
                      .toList(),
                ),
                Chip(visualDensity: VisualDensity.compact, label: Text(altText)),
                SizedBox(
                  width: isCompact ? 150 : 185,
                  child: TextField(
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.search, size: 16),
                      hintText: 'Search...',
                    ),
                    onChanged: widget.onSearchChanged,
                  ),
                ),
                IconButton(
                  key: const Key('toggle-right-inspector'),
                  tooltip: 'Day Inspector & Moon Phase',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    setState(() {
                      if (MediaQuery.of(context).size.width >= 880) {
                        _showRightOverride = !(isDesktop ? (_showRightOverride ?? true) : (_showRightOverride ?? false));
                      } else {
                        _narrowPanel = _narrowPanel == 'right' ? null : 'right';
                      }
                    });
                  },
                  icon: const Icon(Icons.nights_stay_outlined, size: 18),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isCompact ? 220 : 340),
                  child: TextField(
                    key: const Key('nl-quick-add-field'),
                    controller: _nlCtrl,
                    decoration: const InputDecoration(
                      isDense: true,
                      prefixIcon: Icon(Icons.bolt, size: 16),
                      hintText: 'Natural quick-add (e.g. Dentist tomorrow 2:30pm #personal)',
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _submitNaturalAdd(),
                  ),
                ),
                FilledButton.tonal(
                  key: const Key('nl-quick-add-btn'),
                  onPressed: nlText.isEmpty ? null : _submitNaturalAdd,
                  child: const Text('Quick Add'),
                ),
                if (nlPreview != null)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${nlPreview.title} · ${nlPreview.date.toIso()} '
                      '${nlPreview.allDay ? 'All-day' : '${nlPreview.hour.toString().padLeft(2, '0')}:${nlPreview.minute.toString().padLeft(2, '0')}'} '
                      '#${nlPreview.category}${nlPreview.rrule != null ? ' · ${nlPreview.rrule}' : ''}',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  CivilDate _stepPeriod(int dir) {
    switch (widget.viewMode) {
      case CalendarViewMode.day:
        return ChronoMath.addCalendarDelta(widget.selectedDate, CalendarDelta(days: dir));
      case CalendarViewMode.week:
      case CalendarViewMode.workweek:
        return ChronoMath.addCalendarDelta(widget.selectedDate, CalendarDelta(days: 7 * dir));
      case CalendarViewMode.month:
      case CalendarViewMode.agenda:
      case CalendarViewMode.timeline:
        return ChronoMath.addCalendarDelta(widget.selectedDate, CalendarDelta(months: dir));
      case CalendarViewMode.quarter:
        return ChronoMath.addCalendarDelta(widget.selectedDate, CalendarDelta(months: 3 * dir));
      case CalendarViewMode.year:
        return ChronoMath.addCalendarDelta(widget.selectedDate, CalendarDelta(years: dir));
      case CalendarViewMode.multiYear:
        return ChronoMath.addCalendarDelta(widget.selectedDate, CalendarDelta(years: 4 * dir));
    }
  }

  Future<void> _openJumpDialog(BuildContext context) async {
    final ctrl = TextEditingController(text: widget.selectedDate.toIso());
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
    if (picked != null) widget.onSelectDate(picked);
  }

  Widget _buildActiveView(BuildContext context) {
    switch (widget.viewMode) {
      case CalendarViewMode.day:
        return _buildDayView();
      case CalendarViewMode.week:
        return _buildWeekView(workweekOnly: false);
      case CalendarViewMode.workweek:
        return _buildWeekView(workweekOnly: true);
      case CalendarViewMode.month:
        return _buildMonthGrid(widget.selectedDate.year, widget.selectedDate.month);
      case CalendarViewMode.quarter:
        return _buildQuarterView();
      case CalendarViewMode.year:
        return _buildYearView(widget.selectedDate.year);
      case CalendarViewMode.multiYear:
        return _buildMultiYearView();
      case CalendarViewMode.agenda:
        return _buildAgendaView();
      case CalendarViewMode.timeline:
        return _buildTimelineView();
    }
  }

  Widget _buildDayView() {
    final now = (widget.clock ?? DateTime.now)();
    final today = CivilDate(now.year, now.month, now.day);
    final isToday = widget.selectedDate == today;
    final dayEntries = _filteredEntriesForDate(widget.selectedDate);

    return ListView.builder(
      itemCount: 14,
      itemBuilder: (_, idx) {
        final hr = idx + 7;
        final matches = dayEntries.where((e) => e.hour == hr || (e.allDay && hr == 7)).toList();
        final showNowLine = isToday && now.hour == hr;

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showNowLine) _buildCurrentTimeIndicator(now),
            ListTile(
              dense: true,
              leading: Text('${hr.toString().padLeft(2, '0')}:00'),
              onTap: () => widget.onAddAtHour?.call(hr),
              title: matches.isEmpty
                  ? const Text('— (tap slot to schedule)', style: TextStyle(color: Colors.grey, fontSize: 12))
                  : Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: matches.map((e) {
                        final catColor = Color(ChronoCategories.byId(e.category).colorValue);
                        return ActionChip(
                          avatar: CircleAvatar(backgroundColor: catColor, radius: 5),
                          label: Text('${e.title} (${e.kind.name})'),
                          onPressed: e.isVirtualHoliday
                              ? null
                              : () => widget.onEditEntry?.call(e, widget.selectedDate),
                        );
                      }).toList(),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCurrentTimeIndicator(DateTime now) {
    final label = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    return Padding(
      key: const Key('current-time-line'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
          ),
          const Expanded(child: Divider(color: Color(0xFFEF4444), thickness: 2, height: 2)),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(color: Color(0xFFEF4444), fontSize: 10, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _buildWeekView({required bool workweekOnly}) {
    final now = (widget.clock ?? DateTime.now)();
    final today = CivilDate(now.year, now.month, now.day);
    final dow = ChronoMath.isoWeekday(widget.selectedDate);
    final offset = (dow - widget.firstDayOfWeek + 7) % 7;
    final weekStart = ChronoMath.addCalendarDelta(widget.selectedDate, CalendarDelta(days: -offset));
    final days = [
      for (var i = 0; i < 7; i++) ChronoMath.addCalendarDelta(weekStart, CalendarDelta(days: i)),
    ].where((d) => !workweekOnly || !widget.weekendDays.contains(ChronoMath.isoWeekday(d))).toList();

    return Row(
      children: days.map((d) {
        final entries = _filteredEntriesForDate(d);
        final selected = d == widget.selectedDate;
        final isToday = d == today;
        return Expanded(
          child: InkWell(
            onTap: () => widget.onSelectDate(d),
            child: Card(
              shape: RoundedRectangleBorder(
                side: BorderSide(
                  color: selected ? Theme.of(context).colorScheme.primary : Colors.transparent,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${ChronoMath.weekdayShort(ChronoMath.isoWeekday(d))} ${d.day}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: isToday ? const Color(0xFFEF4444) : null,
                      ),
                    ),
                    if (isToday) _buildCurrentTimeIndicator(now),
                    const Divider(height: 8),
                    Expanded(
                      child: ListView(
                        children: entries.map((e) {
                          final color = Color(ChronoCategories.byId(e.category).colorValue);
                          return InkWell(
                            onTap: e.isVirtualHoliday ? null : () => widget.onEditEntry?.call(e, d),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(5),
                                border: Border(left: BorderSide(color: color, width: 3)),
                              ),
                              child: Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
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
    final lead = (ChronoMath.isoWeekday(first) - widget.firstDayOfWeek + 7) % 7;
    final daysInM = ChronoMath.daysInMonth(year, month);
    final cells = lead + daysInM;
    final rows = (cells / 7).ceil();
    final primary = Theme.of(context).colorScheme.primary;
    final borderCol = Theme.of(context).dividerColor;

    // Multi-day spanning lookup for active range
    final multiDayEntries = widget.repository.allEntries
        .where((e) =>
            _enabledCategories.contains(e.category) &&
            e.endDate != null &&
            e.endDate!.compareTo(e.date) > 0)
        .toList();

    return Column(
      children: [
        if (!compact)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: List.generate(7, (i) {
                final iso = ((widget.firstDayOfWeek - 1 + i) % 7) + 1;
                return Expanded(
                  child: Center(
                    child: Text(
                      ChronoMath.weekdayShort(iso),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                );
              }),
            ),
          ),
        Expanded(
          child: Column(
            children: List.generate(rows, (rowIdx) {
              return Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: List.generate(7, (colIdx) {
                    final idx = rowIdx * 7 + colIdx;
                    final dayNum = idx - lead + 1;
                    if (dayNum < 1 || dayNum > daysInM) {
                      return const Expanded(child: SizedBox.shrink());
                    }
                    final d = CivilDate(year, month, dayNum);
                    final isWknd = widget.weekendDays.contains(ChronoMath.isoWeekday(d));
                    if (compact) {
                      return Expanded(
                        child: InkWell(
                          onTap: () => widget.onSelectDate(d),
                          child: Container(
                            margin: const EdgeInsets.all(1),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: d == widget.selectedDate ? primary : borderCol.withValues(alpha: 0.4),
                              ),
                              color: isWknd ? Colors.grey.withValues(alpha: 0.08) : null,
                            ),
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('$dayNum', style: const TextStyle(fontSize: 10)),
                              ),
                            ),
                          ),
                        ),
                      );
                    }

                    final allDayItems = _filteredEntriesForDate(d);
                    final spanHits = multiDayEntries
                        .where((e) => d.compareTo(e.date) >= 0 && d.compareTo(e.endDate!) <= 0)
                        .toList();
                    final singlePills = allDayItems
                        .where((item) => !spanHits.any((sp) => sp.id == item.id))
                        .toList();
                    final selected = d == widget.selectedDate;

                    return Expanded(
                      child: InkWell(
                        onTap: () => widget.onSelectDate(d),
                        onDoubleTap: () {
                          widget.onSelectDate(d);
                          widget.onAddQuickEntry();
                        },
                        child: Container(
                          margin: const EdgeInsets.all(1.5),
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: selected ? primary : borderCol.withValues(alpha: 0.55),
                              width: selected ? 1.6 : 0.9,
                            ),
                            color: selected
                                ? primary.withValues(alpha: 0.10)
                                : (isWknd ? Colors.grey.withValues(alpha: 0.07) : null),
                          ),
                          child: LayoutBuilder(
                            builder: (_, cellBox) {
                              final h = cellBox.maxHeight;
                              if (h < 22) {
                                return ClipRect(
                                  child: Align(
                                    alignment: Alignment.topLeft,
                                    child: Text(
                                      '$dayNum',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              return ClipRect(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          '$dayNum',
                                          style: TextStyle(
                                            fontSize: h < 34 ? 10 : 11.5,
                                            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                                          ),
                                        ),
                                        const Spacer(),
                                        if (h < 48 && allDayItems.isNotEmpty)
                                          ...allDayItems.take(3).map(
                                                (e) => Padding(
                                                  padding: const EdgeInsets.only(left: 2),
                                                  child: CircleAvatar(
                                                    backgroundColor: Color(ChronoCategories.byId(e.category).colorValue),
                                                    radius: 2.5,
                                                  ),
                                                ),
                                              )
                                        else if (allDayItems.length > 2)
                                          Text(
                                            '+${allDayItems.length - 1}',
                                            style: TextStyle(fontSize: 9.5, color: primary, fontWeight: FontWeight.w600),
                                          ),
                                      ],
                                    ),
                                    if (h >= 46 && spanHits.isNotEmpty)
                                      ...spanHits.take(1).map((sp) {
                                        final col = Color(ChronoCategories.byId(sp.category).colorValue);
                                        final startsToday = sp.date == d;
                                        final endsToday = sp.endDate == d;
                                        return Container(
                                          height: 14,
                                          margin: const EdgeInsets.only(top: 1),
                                          padding: const EdgeInsets.symmetric(horizontal: 3),
                                          decoration: BoxDecoration(
                                            color: col.withValues(alpha: 0.28),
                                            borderRadius: BorderRadius.horizontal(
                                              left: startsToday ? const Radius.circular(4) : Radius.zero,
                                              right: endsToday ? const Radius.circular(4) : Radius.zero,
                                            ),
                                          ),
                                          child: Text(
                                            startsToday || colIdx == 0 ? sp.title : ' ',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600),
                                          ),
                                        );
                                      }),
                                    if (h >= 48 && singlePills.isNotEmpty)
                                      Expanded(
                                        child: SingleChildScrollView(
                                          physics: const NeverScrollableScrollPhysics(),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.stretch,
                                            children: [
                                              for (final pill in singlePills.take(2))
                                                Container(
                                                  margin: const EdgeInsets.only(top: 1.5),
                                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: Color(ChronoCategories.byId(pill.category).colorValue)
                                                        .withValues(alpha: 0.22),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    pill.title,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(fontSize: 9.5),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildQuarterView() {
    final qStartMonth = ((widget.selectedDate.month - 1) ~/ 3) * 3 + 1;
    return Row(
      children: [
        for (var m = qStartMonth; m < qStartMonth + 3; m++)
          Expanded(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  children: [
                    Text('${ChronoMath.monthName(m)} ${widget.selectedDate.year}'),
                    Expanded(child: _buildMonthGrid(widget.selectedDate.year, m, compact: true)),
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
            widget.onSelectDate(CivilDate(year, m, 1));
            widget.onChangeViewMode(CalendarViewMode.month);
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
        final y = widget.selectedDate.year + idx;
        final leap = ChronoMath.isLeapYear(y);
        final fri13 = ChronoMath.findFridayThe13ths(y, y).length;
        return InkWell(
          onTap: () {
            widget.onSelectDate(CivilDate(y, 1, 1));
            widget.onChangeViewMode(CalendarViewMode.year);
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
    final items = widget.repository
        .searchEntries(widget.searchQuery)
        .where((e) => _enabledCategories.contains(e.category))
        .toList();
    if (items.isEmpty) {
      return const Center(child: Text('No events or tasks match your search.'));
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (_, idx) {
        final e = items[idx];
        final cat = ChronoCategories.byId(e.category);
        return ListTile(
          leading: Checkbox(
            value: e.completed,
            onChanged: (_) => widget.onToggleComplete(e.id),
          ),
          title: Row(
            children: [
              CircleAvatar(backgroundColor: Color(cat.colorValue), radius: 5),
              const SizedBox(width: 8),
              Expanded(child: Text(e.title)),
            ],
          ),
          subtitle: Text(
            '${e.date.toIso()} · ${e.kind.name} · ${cat.label}'
            '${e.rrule != null ? ' · ${e.rrule}' : ''}'
            '${e.exdates.isNotEmpty ? ' · -${e.exdates.length} exdate' : ''}'
            '${e.rdates.isNotEmpty ? ' · +${e.rdates.length} rdate' : ''}',
          ),
          trailing: IconButton(
            tooltip: 'Edit item',
            icon: const Icon(Icons.edit_outlined, size: 18),
            onPressed: () => widget.onEditEntry?.call(e, e.date),
          ),
          onTap: () => widget.onSelectDate(e.date),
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
    final items = widget.repository.allEntries.where((e) => e.kind == EntryKind.milestone).toList();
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
