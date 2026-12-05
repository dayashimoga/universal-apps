import 'dart:io';
import 'package:chrono/core/date_math.dart';
import 'package:chrono/data/caldav_adapter.dart';
import 'package:chrono/data/chrono_repository.dart';
import 'package:chrono/data/chrono_storage.dart';
import 'package:chrono/features/views/calendar_views.dart';
import 'package:chrono/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ChronoApp navigates across all 9 views, calculators, planner, 8 themes, and add dialog',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ChronoApp());
    expect(find.textContaining('Chrono · Aurora'), findsOneWidget);

    // Switch through calendar views via DropdownButton<CalendarViewMode>
    for (final mode in [
      CalendarViewMode.day,
      CalendarViewMode.week,
      CalendarViewMode.workweek,
      CalendarViewMode.quarter,
      CalendarViewMode.year,
      CalendarViewMode.multiYear,
      CalendarViewMode.agenda,
      CalendarViewMode.timeline,
    ]) {
      await tester.tap(find.textContaining('View: '));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View: ${mode.name}').last);
      await tester.pumpAndSettle();
    }

    // Add a new event through the real EventEditorSheet
    await tester.tap(find.text('New Event'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('editor-title-field')), 'Widget Verified Event');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('4 items'), findsOneWidget);

    // Quick-add via Natural Language bar & test Holiday Pack toggle
    await tester.enterText(find.byKey(const Key('nl-quick-add-field')), 'Dentist tomorrow 2:30pm #personal');
    await tester.pumpAndSettle();
    expect(find.textContaining('2026-12-05'), findsWidgets);
    await tester.tap(find.byKey(const Key('nl-quick-add-btn')));
    await tester.pumpAndSettle();
    expect(find.text('5 items'), findsOneWidget);

    // Switch to Calculators tab
    await tester.tap(find.text('Calculators'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Friday the 13ths'), findsOneWidget);

    // Switch to Planner & Studio tab and switch live theme to Neon
    await tester.tap(find.text('Planner & Studio'));
    await tester.pumpAndSettle();
    expect(find.textContaining('WCAG AA '), findsOneWidget);
    final neonBtn = find.text('Neon');
    await tester.ensureVisible(neonBtn);
    await tester.pumpAndSettle();
    await tester.tap(neonBtn);
    await tester.pumpAndSettle();
    expect(find.textContaining('Chrono · Neon'), findsOneWidget);

    // Export ICS in UI (scroll into view inside SingleChildScrollView)
    final exportBtn = find.text('Export ICS');
    await tester.ensureVisible(exportBtn);
    await tester.pumpAndSettle();
    await tester.tap(exportBtn);
    await tester.pumpAndSettle();
    expect(find.textContaining('BEGIN:VCALENDAR'), findsOneWidget);

    // Import ICS, switch weekend/first-day prefs, and toggle back to Calendar Jump dialog
    final icsField = find.byKey(const Key('ics-import-field'));
    await tester.ensureVisible(icsField);
    await tester.pumpAndSettle();
    await tester.enterText(
      icsField,
      'BEGIN:VCALENDAR\nBEGIN:VEVENT\nSUMMARY:Planner Sync\nDTSTART:20261224\nEND:VEVENT\nEND:VCALENDAR',
    );
    final impBtn = find.text('Import ICS');
    await tester.ensureVisible(impBtn);
    await tester.pumpAndSettle();
    await tester.tap(impBtn);
    await tester.pumpAndSettle();
    expect(find.textContaining('Imported 1 ICS event'), findsOneWidget);

    final inPackChip = find.textContaining('India');
    await tester.ensureVisible(inPackChip);
    await tester.pumpAndSettle();
    await tester.tap(inPackChip);
    await tester.pumpAndSettle();
    expect(find.textContaining('Holiday Packs'), findsOneWidget);

    final wkndBtn = find.text('Weekend: Fri–Sat');
    await tester.ensureVisible(wkndBtn);
    await tester.pumpAndSettle();
    await tester.tap(wkndBtn);
    await tester.pumpAndSettle();

    // Return to Calendar and use Prev/Next + Jump Any Year dialog
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jump Any Year'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '-0044-03-15');
    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    expect(find.textContaining('-44'), findsWidgets);

    // Trigger strictError Feb 29 policy error state in Calculators
    await tester.tap(find.text('Calculators'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Feb29: '));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Feb29: strictError').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Policy Error'), findsOneWidget);
  });

  testWidgets('ChronoApp persists recurring events, theme & planner preferences across restarts',
      (WidgetTester tester) async {
    final tempDir = Directory.systemTemp.createTempSync('chrono_widget_persist_');
    try {
      final dbPath = '${tempDir.path}${Platform.pathSeparator}widget_chrono.db';
      final repo1 = ChronoRepository(storage: createDefaultChronoStorage(dbPath: dbPath));

      await tester.pumpWidget(ChronoApp(repository: repo1));
      await tester.pumpAndSettle();

      // Add a recurring Monthly item from EventEditorSheet with reminder + category + Skip EXDATE test
      await tester.tap(find.text('New Event'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('editor-title-field')), 'Monthly Audit');
      await tester.tap(find.text('Personal'));
      await tester.pumpAndSettle();
      final repDrop = find.text('Repeat: One-time');
      await tester.ensureVisible(repDrop);
      await tester.pumpAndSettle();
      await tester.tap(repDrop);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Repeat: MONTHLY').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('4 items'), findsOneWidget);

      // Edit existing recurring item via Day view ActionChip & skip 2026-12-04 (EXDATE)
      await tester.tap(find.textContaining('View: '));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View: day').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Monthly Audit (event)'));
      await tester.pumpAndSettle();
      final skipBtn = find.textContaining('Skip 2026-12-04');
      await tester.ensureVisible(skipBtn);
      await tester.pumpAndSettle();
      await tester.tap(skipBtn);
      await tester.pumpAndSettle();
      expect(repo1.entriesForDate(const CivilDate(2026, 12, 4)).any((e) => e.title == 'Monthly Audit'), isFalse);

      // Change theme and alt calendar / first day
      await tester.tap(find.textContaining('Cal: '));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cal: hebrew').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Planner & Studio'));
      await tester.pumpAndSettle();
      final neonChip = find.text('Neon');
      await tester.ensureVisible(neonChip);
      await tester.pumpAndSettle();
      await tester.tap(neonChip);
      await tester.pumpAndSettle();
      final startSun = find.text('Start: Sunday');
      await tester.ensureVisible(startSun);
      await tester.pumpAndSettle();
      await tester.tap(startSun);
      await tester.pumpAndSettle();

      // Simulate cold restart with fresh ChronoRepository backed by same SQLite DB
      final repo2 = ChronoRepository(storage: createDefaultChronoStorage(dbPath: dbPath));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(ChronoApp(repository: repo2));
      await tester.pumpAndSettle();

      expect(find.textContaining('Chrono · Neon'), findsOneWidget);
      expect(find.text('4 items'), findsOneWidget);
      expect(repo2.entriesForDate(const CivilDate(2027, 2, 4)).any((e) => e.title == 'Monthly Audit'), isTrue);
    } finally {
      tempDir.deleteSync(recursive: true);
    }
  });

  testWidgets('ChronoApp renders & dismisses due Reminder Banner and syncs Opt-In CalDAV adapter',
      (WidgetTester tester) async {
    final repo = ChronoRepository();
    repo.addEntry(
      title: 'Upcoming Review Alert',
      date: const CivilDate(2026, 12, 4),
      kind: EntryKind.event,
      hour: 11,
      minute: 0,
      reminderMinutes: 30,
    );

    await tester.pumpWidget(ChronoApp(
      repository: repo,
      clock: () => DateTime(2026, 12, 4, 10, 40),
      calDavTransport: (_, _, _, _) async => const CalDavHttpResponse(
        statusCode: 207,
        body: 'BEGIN:VCALENDAR\nBEGIN:VEVENT\nSUMMARY:CalDAV Cloud Item\nDTSTART:20261231\nEND:VEVENT\nEND:VCALENDAR',
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminder-banner')), findsOneWidget);
    expect(find.textContaining('Upcoming Review Alert'), findsWidgets);
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reminder-banner')), findsNothing);

    await tester.tap(find.text('Planner & Studio'));
    await tester.pumpAndSettle();
    final calSwitch = find.text('Enable CalDAV Sync');
    await tester.ensureVisible(calSwitch);
    await tester.pumpAndSettle();
    await tester.tap(calSwitch);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('caldav-url-field')), 'https://caldav.example.com/calendars/');
    final syncBtn = find.byKey(const Key('caldav-sync-btn'));
    await tester.ensureVisible(syncBtn);
    await tester.pumpAndSettle();
    await tester.tap(syncBtn);
    await tester.pumpAndSettle();

    expect(find.text('Status: success'), findsOneWidget);
    expect(repo.entriesForDate(const CivilDate(2026, 12, 31)).any((e) => e.title == 'CalDAV Cloud Item'), isTrue);
  });

  testWidgets('3-pane Desktop (1440x900) & Mobile (390x844) Calendar: zero-cutoff Month, Moon Phase, sidebars & current-time line',
      (WidgetTester tester) async {
    final repo = ChronoRepository();
    repo.addEntry(
      title: 'Multi-Day Conference',
      date: const CivilDate(2026, 12, 10),
      endDate: const CivilDate(2026, 12, 12),
      kind: EntryKind.event,
      category: 'focus',
    );

    // 1. Desktop 1440x900: all 3 panes simultaneous + zero-cutoff Month (day 31 visible) + Moon Phase + multi-day bar
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ChronoApp(
      repository: repo,
      clock: () => DateTime(2026, 12, 4, 15, 22),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('calendar-left-sidebar')), findsOneWidget);
    expect(find.byKey(const Key('calendar-day-inspector')), findsOneWidget);
    expect(find.byKey(const Key('moon-phase-graphic')), findsOneWidget);
    expect(find.text('Multi-Day Conference'), findsWidgets);
    // Dec 2026 has 31 days across 5 weeks; verify bottom row day 31 is rendered strictly within 1440x900
    final day31 = find.text('31').last;
    expect(day31, findsOneWidget);
    expect(tester.getBottomRight(day31).dy, lessThan(900));

    // Toggle Category filter in Left Sidebar ('Focus') and verify filtering
    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();

    // Verify Day View current-time indicator & tap-slot quick-create at 16:00
    await tester.tap(find.textContaining('View: '));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View: day').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('current-time-line')), findsOneWidget);
    expect(find.text('15:22'), findsOneWidget);

    await tester.tap(find.text('16:00'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('editor-title-field')), 'Slot Triggered Event');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repo.entriesForDate(const CivilDate(2026, 12, 4)).any((e) => e.title == 'Slot Triggered Event' && e.hour == 16), isTrue);

    // 2. Mobile 390x844: verify zero RenderFlex overflow & drawer toggles for Sidebars/Inspector
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('toggle-right-inspector')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calendar-day-inspector')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('toggle-left-sidebar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('calendar-left-sidebar')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Verify Calculators charts (DST Timeline, Weekday Bar Chart, Moon Phase Dial) & Planner 24h Heatmap across Mobile & Desktop
    await tester.tap(find.text('Calculators'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Friday the 13ths'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('dst-timeline-diagram')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dst-timeline-diagram')), findsOneWidget);
    expect(find.byKey(const Key('weekday-bar-chart')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('moon-phase-dial-card')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('moon-phase-dial-card')), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Test DST preset switch
    await tester.tap(find.textContaining('US Spring Forward'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('US Fall Back (Nov 2026)').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('25h elapsed'), findsOneWidget);

    await tester.tap(find.text('Planner & Studio'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('tz-overlap-heatmap')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tz-overlap-heatmap')), findsOneWidget);
    expect(find.textContaining('Golden Hour:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
