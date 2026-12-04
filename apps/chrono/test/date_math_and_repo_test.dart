import 'package:chrono/core/date_math.dart';
import 'package:chrono/data/chrono_repository.dart';
import 'package:chrono/theme/chrono_themes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ChronoMath matches Rust/published reference vectors across calendars', () {
    expect(ChronoMath.isLeapYear(1900), isFalse);
    expect(ChronoMath.isLeapYear(2000), isTrue);
    expect(ChronoMath.isLeapYear(2024), isTrue);

    expect(ChronoMath.toIsoWeek(const CivilDate(2020, 12, 31)).isoWeek, 53);
    expect(ChronoMath.toIsoWeek(const CivilDate(2025, 12, 29)).isoYear, 2026);

    expect(ChronoMath.formatAltCalendar(const CivilDate(2024, 7, 8), AltCalendarKind.islamicTabular), 'AH 1446-01-01');
    expect(ChronoMath.formatAltCalendar(const CivilDate(2024, 10, 3), AltCalendarKind.hebrew), 'AM 5785-7-1');
    expect(ChronoMath.formatAltCalendar(const CivilDate(1582, 10, 14), AltCalendarKind.julian), 'Jul 1582-10-04');
    expect(ChronoMath.formatAltCalendar(const CivilDate(1582, 10, 15), AltCalendarKind.julian), 'Jul 1582-10-05');
    expect(ChronoMath.formatAltCalendar(const CivilDate(2000, 1, 6), AltCalendarKind.lunar), contains('New Moon'));

    // Month-end & Feb 29 policies
    expect(
      ChronoMath.addCalendarDelta(
        const CivilDate(2023, 1, 31),
        const CalendarDelta(months: 1),
        mePolicy: MonthEndPolicy.overflow,
      ),
      const CivilDate(2023, 3, 3),
    );
    expect(
      () => ChronoMath.addCalendarDelta(
        const CivilDate(2024, 2, 29),
        const CalendarDelta(years: 1),
        feb29Policy: Feb29Policy.strictError,
      ),
      throwsStateError,
    );

    final diff = ChronoMath.diffDates(
      const CivilDate(2026, 12, 4),
      const CivilDate(2026, 12, 11),
      inclusive: true,
    );
    expect(diff.exactDays, 7);
    expect(diff.inclusiveDays, 8);
    expect(diff.businessDays, 6);

    expect(ChronoMath.findFridayThe13ths(2026, 2026).length, 3);
    expect(ChronoMath.findMatchingYears(2024, 1990, 2060), contains(2052));
    expect(ChronoMath.weekdayDistribution(const CivilDate(2026, 1, 1), const CivilDate(2026, 1, 7)),
        [1, 1, 1, 1, 1, 1, 1]);

    final nySlot = ChronoMath.supportedZones.firstWhere((z) => z.zoneId == 'America/New_York');
    expect(ChronoMath.zoneOffsetMinutesForDate(nySlot, const CivilDate(2026, 1, 15)), -300);
    expect(ChronoMath.zoneOffsetMinutesForDate(nySlot, const CivilDate(2026, 7, 15)), -240);
  });

  test('ChronoRepository supports events, recurring lookup, search, ICS/JSON/CSV & 8 themes', () {
    expect(ChronoThemes.catalog.length, 8);

    final repo = ChronoRepository();
    final initialLen = repo.allEntries.length;
    final added = repo.addEntry(
      title: 'Audit Review',
      date: const CivilDate(2026, 12, 20),
      kind: EntryKind.task,
    );
    expect(repo.allEntries.length, initialLen + 1);
    repo.toggleTaskCompleted(added.id);
    expect(repo.searchEntries('Audit').single.completed, isTrue);

    final ics = repo.exportAsIcs();
    expect(ics, contains('Audit Review'));
    expect(repo.exportAsCsv(), contains('Audit Review'));

    final backup = repo.exportAsJson();
    repo.deleteEntry(added.id);
    expect(repo.allEntries.length, initialLen);
    expect(repo.restoreFromJsonBackup(backup), initialLen + 1);

    final impCount = repo.importFromIcs(
      'BEGIN:VCALENDAR\nBEGIN:VEVENT\nSUMMARY:Imported Sprint\nDTSTART:20261230\nEND:VEVENT\nEND:VCALENDAR',
    );
    expect(impCount, 1);
    expect(repo.entriesForDate(const CivilDate(2026, 12, 30)).single.title, 'Imported Sprint');

    // Negative years & EU DST offset rules & reverse diff
    expect(const CivilDate(-44, 3, 15).toIso(), '-0044-03-15');
    expect(CivilDate.tryParseIso('bad-date'), isNull);
    final lonSlot = ChronoMath.supportedZones.firstWhere((z) => z.zoneId == 'Europe/London');
    expect(ChronoMath.zoneOffsetMinutesForDate(lonSlot, const CivilDate(2026, 7, 1)), 60);
    expect(ChronoMath.zoneOffsetMinutesForDate(lonSlot, const CivilDate(2026, 12, 1)), 0);
    final revDiff = ChronoMath.diffDates(const CivilDate(2026, 3, 10), const CivilDate(2026, 1, 5));
    expect(revDiff.exactDays, lessThan(0));
  });
}
