import 'package:flutter/material.dart';
import 'core/date_math.dart';
import 'data/chrono_repository.dart';
import 'features/calculators/intelligence_views.dart';
import 'features/planner/event_editor_sheet.dart';
import 'features/planner/planner_and_studio.dart';
import 'features/views/calendar_views.dart';
import 'theme/chrono_themes.dart';

void main() {
  runApp(const ChronoApp());
}

class ChronoApp extends StatefulWidget {
  const ChronoApp({super.key, this.repository});

  final ChronoRepository? repository;

  @override
  State<ChronoApp> createState() => _ChronoAppState();
}

class _ChronoAppState extends State<ChronoApp> {
  late final ChronoRepository _repo;

  late ChronoThemeId _themeId;
  late double _fontScale;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? ChronoRepository();
    _themeId = _repo.loadPreferredTheme();
    _fontScale = _repo.loadPreferredFontScale();
  }

  @override
  Widget build(BuildContext context) {
    final spec = ChronoThemes.byId(_themeId);
    return MaterialApp(
      title: 'Chrono',
      debugShowCheckedModeBanner: false,
      theme: spec.toThemeData(fontScale: _fontScale),
      home: _ChronoHomeShell(
        repo: _repo,
        themeSpec: spec,
        fontScale: _fontScale,
        onChangeTheme: (id) {
          _repo.savePreferredTheme(id);
          setState(() => _themeId = id);
        },
        onChangeFontScale: (s) {
          _repo.savePreferredFontScale(s);
          setState(() => _fontScale = s);
        },
      ),
    );
  }
}

class _ChronoHomeShell extends StatefulWidget {
  const _ChronoHomeShell({
    required this.repo,
    required this.themeSpec,
    required this.fontScale,
    required this.onChangeTheme,
    required this.onChangeFontScale,
  });

  final ChronoRepository repo;
  final ChronoThemeSpec themeSpec;
  final double fontScale;
  final ValueChanged<ChronoThemeId> onChangeTheme;
  final ValueChanged<double> onChangeFontScale;

  @override
  State<_ChronoHomeShell> createState() => _ChronoHomeShellState();
}

class _ChronoHomeShellState extends State<_ChronoHomeShell> {
  int _navIndex = 0;
  CivilDate _selectedDate = const CivilDate(2026, 12, 4);
  CalendarViewMode _viewMode = CalendarViewMode.month;
  late AltCalendarKind _altCal;
  late Set<int> _weekendDays;
  late int _firstDay;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _altCal = widget.repo.loadPreferredAltCalendar();
    _weekendDays = widget.repo.loadPreferredWeekendDays();
    _firstDay = widget.repo.loadPreferredFirstDay();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Chrono · ${widget.themeSpec.name}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(child: Text('${widget.repo.allEntries.length} items')),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(8),
        child: _buildBody(context),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (i) => setState(() => _navIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.calendar_month), label: 'Calendar'),
          NavigationDestination(icon: Icon(Icons.calculate), label: 'Calculators'),
          NavigationDestination(icon: Icon(Icons.tune), label: 'Planner & Studio'),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    switch (_navIndex) {
      case 0:
        return CalendarWorkspaceView(
          selectedDate: _selectedDate,
          viewMode: _viewMode,
          altCalendar: _altCal,
          weekendDays: _weekendDays,
          firstDayOfWeek: _firstDay,
          searchQuery: _searchQuery,
          repository: widget.repo,
          onSelectDate: (d) => setState(() => _selectedDate = d),
          onChangeViewMode: (m) => setState(() => _viewMode = m),
          onChangeAltCalendar: (c) {
            widget.repo.savePreferredAltCalendar(c);
            setState(() => _altCal = c);
          },
          onSearchChanged: (q) => setState(() => _searchQuery = q),
          onToggleComplete: (id) => setState(() => widget.repo.toggleTaskCompleted(id)),
          onAddQuickEntry: () => _openEditor(context),
          onEditEntry: (entry, occDate) => _openEditor(
            context,
            existing: entry,
            occurrenceDate: occDate,
          ),
          onQuickNaturalAdd: (rawText) => setState(() {
            widget.repo.addQuickNaturalEntry(rawText, anchor: _selectedDate);
          }),
        );
      case 1:
        return IntelligenceAndCalcView(
          weekendDays: _weekendDays,
          holidays: widget.repo.holidayDateSetForYears(2020, 2030),
        );
      default:
        return PlannerAndStudioView(
          selectedDate: _selectedDate,
          themeId: widget.themeSpec.id,
          fontScale: widget.fontScale,
          weekendDays: _weekendDays,
          firstDayOfWeek: _firstDay,
          repository: widget.repo,
          onChangeTheme: widget.onChangeTheme,
          onChangeFontScale: widget.onChangeFontScale,
          onChangeWeekendDays: (w) {
            widget.repo.savePreferredWeekendDays(w);
            setState(() => _weekendDays = w);
          },
          onChangeFirstDay: (d) {
            widget.repo.savePreferredFirstDay(d);
            setState(() => _firstDay = d);
          },
          onRepositoryUpdated: () => setState(() {}),
        );
    }
  }

  Future<void> _openEditor(
    BuildContext shellContext, {
    ChronoEntry? existing,
    CivilDate? occurrenceDate,
  }) async {
    final res = await EventEditorSheet.show(
      shellContext,
      anchorDate: _selectedDate,
      existing: existing,
      occurrenceDate: occurrenceDate,
    );
    if (res == null) return;
    setState(() {
      if (res.skipDate != null && existing != null) {
        widget.repo.skipOccurrence(existing.id, res.skipDate!);
      } else if (res.deletedId != null) {
        widget.repo.deleteEntry(res.deletedId!);
      } else if (res.savedEntry != null) {
        final s = res.savedEntry!;
        if (existing != null && !existing.isVirtualHoliday) {
          widget.repo.updateEntry(s);
        } else {
          widget.repo.addEntry(
            title: s.title,
            date: s.date,
            endDate: s.endDate,
            kind: s.kind,
            hour: s.hour,
            minute: s.minute,
            endHour: s.endHour,
            endMinute: s.endMinute,
            allDay: s.allDay,
            category: s.category,
            location: s.location,
            reminderMinutes: s.reminderMinutes,
            rrule: s.rrule,
            exdates: s.exdates,
            rdates: s.rdates,
            notes: s.notes,
          );
        }
      }
    });
  }
}
