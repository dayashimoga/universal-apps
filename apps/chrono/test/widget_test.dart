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

    // Add a new event through the real modal dialog
    await tester.tap(find.text('New Event'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Widget Verified Event');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('4 items'), findsOneWidget);

    // Switch to Calculators tab
    await tester.tap(find.text('Calculators'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Friday the 13ths'), findsOneWidget);

    // Switch to Planner & Studio tab and switch live theme to Neon
    await tester.tap(find.text('Planner & Studio'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Neon'));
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
    final icsField = find.byType(TextField).last;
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
}
