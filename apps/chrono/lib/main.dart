import 'package:flutter/material.dart';
import 'core/date_math.dart';
import 'data/chrono_repository.dart';
import 'features/calculators/intelligence_views.dart';
import 'features/planner/planner_and_studio.dart';
import 'features/views/calendar_views.dart';
import 'theme/chrono_themes.dart';

void main() {
  runApp(const ChronoApp());
}

class ChronoApp extends StatefulWidget {
  const ChronoApp({super.key});

  @override
  State<ChronoApp> createState() => _ChronoAppState();
}

class _ChronoAppState extends State<ChronoApp> {
  final ChronoRepository _repo = ChronoRepository();

  ChronoThemeId _themeId = ChronoThemeId.aurora;
  double _fontScale = 1.0;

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
        onChangeTheme: (id) => setState(() => _themeId = id),
        onChangeFontScale: (s) => setState(() => _fontScale = s),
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
  AltCalendarKind _altCal = AltCalendarKind.iso8601;
  Set<int> _weekendDays = {6, 7};
  int _firstDay = 1;
  String _searchQuery = '';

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
          onChangeAltCalendar: (c) => setState(() => _altCal = c),
          onSearchChanged: (q) => setState(() => _searchQuery = q),
          onToggleComplete: (id) => setState(() => widget.repo.toggleTaskCompleted(id)),
          onAddQuickEntry: () => _openQuickAdd(context),
        );
      case 1:
        return IntelligenceAndCalcView(weekendDays: _weekendDays);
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
          onChangeWeekendDays: (w) => setState(() => _weekendDays = w),
          onChangeFirstDay: (d) => setState(() => _firstDay = d),
          onRepositoryUpdated: () => setState(() {}),
        );
    }
  }

  Future<void> _openQuickAdd(BuildContext shellContext) async {
    final titleCtrl = TextEditingController();
    var kind = EntryKind.event;
    await showDialog<void>(
      context: shellContext,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Add Item (${_selectedDate.toIso()})'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
              DropdownButton<EntryKind>(
                value: kind,
                onChanged: (v) => setDlg(() => kind = v ?? kind),
                items: EntryKind.values
                    .map((k) => DropdownMenuItem(value: k, child: Text(k.name)))
                    .toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                setState(() {
                  widget.repo.addEntry(title: titleCtrl.text, date: _selectedDate, kind: kind);
                });
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
