import 'dart:io';
import 'package:chrono/core/chrono_ffi.dart';
import 'package:chrono/core/date_math.dart';
import 'package:chrono/core/holiday_packs.dart';
import 'package:chrono/core/nl_parser.dart';
import 'package:chrono/core/reminder_queue.dart';
import 'package:chrono/core/rrule_engine.dart';
import 'package:chrono/data/caldav_adapter.dart';
import 'package:chrono/data/chrono_file_io.dart';
import 'package:chrono/data/chrono_repository.dart';
import 'package:chrono/data/chrono_storage.dart';
import 'package:chrono/data/chrono_storage_io.dart' show IoChronoStorage;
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

  test('Live UTF-8 FFI marshaling, SQLite/JSON persistence across restarts & RFC 5545 RRULE/EXDATE/RDATE parity', () {
    final liveBridge = ChronoNativeBridge();
    final tempDir = Directory.systemTemp.createTempSync('chrono_v2_persist_test_');
    try {
      // 1. Live FFI UTF-8 marshaling check when compiled library is present
      if (liveBridge.isNativeLoaded) {
        expect(liveBridge.loadedPath, isNotNull);
        final leapRes = liveBridge.dispatchOp('leap_check', {'year': 2024});
        expect(leapRes?['is_leap'], isTrue);
        expect(liveBridge.dispatchOp('unknown_op', {}), isNull);
        expect(liveBridge.evalJsonIfAvailable('not-json'), contains('"ok":false'));
      }

      // Unloaded / fallback bridge behavior
      final unbundledBridge = ChronoNativeBridge(libraryPath: 'nonexistent_chrono_lib.dll');
      expect(unbundledBridge.isNativeLoaded, isFalse);
      expect(unbundledBridge.loadedPath, isNull);
      expect(unbundledBridge.evalJsonIfAvailable('{"op":"milestones"}'), isNull);
      expect(unbundledBridge.dispatchOp('milestones', {}), isNull);

      // 2. Full RFC 5545 RRULE + EXDATE + RDATE parity across Native FFI and Pure Dart
      for (final b in <ChronoNativeBridge?>[if (liveBridge.isNativeLoaded) liveBridge, null]) {
        final daily = ChronoRRuleEngine.expandOccurrences(
          dtstart: const CivilDate(2026, 12, 1),
          rrule: 'RRULE:FREQ=DAILY;INTERVAL=2;COUNT=4',
          exdates: const [CivilDate(2026, 12, 3)],
          rdates: const [CivilDate(2026, 12, 10)],
          bridge: b,
        );
        expect(daily, const [
          CivilDate(2026, 12, 1),
          CivilDate(2026, 12, 5),
          CivilDate(2026, 12, 7),
          CivilDate(2026, 12, 10),
        ]);

        final weekly = ChronoRRuleEngine.expandOccurrences(
          dtstart: const CivilDate(2026, 12, 1), // Tuesday
          rrule: 'FREQ=WEEKLY;BYDAY=TU,TH;BYMONTH=12;UNTIL=20261210',
          exdates: const [CivilDate(2026, 12, 8)],
          bridge: b,
        );
        expect(weekly, const [
          CivilDate(2026, 12, 1),
          CivilDate(2026, 12, 3),
          CivilDate(2026, 12, 10),
        ]);

        final monthly = ChronoRRuleEngine.expandOccurrences(
          dtstart: const CivilDate(2026, 1, 31),
          rrule: 'FREQ=MONTHLY;BYMONTHDAY=31;COUNT=3',
          bridge: b,
        );
        expect(monthly, const [
          CivilDate(2026, 1, 31),
          CivilDate(2026, 3, 31),
          CivilDate(2026, 5, 31),
        ]);

        final yearly = ChronoRRuleEngine.expandOccurrences(
          dtstart: const CivilDate(2024, 2, 29),
          rrule: 'FREQ=YEARLY;INTERVAL=1;UNTIL=20260301',
          bridge: b,
        );
        expect(yearly, const [
          CivilDate(2024, 2, 29),
          CivilDate(2025, 2, 28),
          CivilDate(2026, 2, 28),
        ]);
      }

      expect(ChronoRRuleEngine.parseRRule('INVALID'), isNull);
      expect(ChronoRRuleEngine.parseRRule('FREQ=HOURLY'), isNull);
      expect(ChronoRRuleEngine.parseRRule('FREQ=DAILY;INTERVAL=bad'), isNull);
      expect(ChronoRRuleEngine.parseRRule('FREQ=DAILY;COUNT=bad'), isNull);
      expect(ChronoRRuleEngine.parseRRule('FREQ=DAILY;UNTIL=bad'), isNull);
      expect(
        ChronoRRuleEngine.expandOccurrences(
          dtstart: const CivilDate(2026, 12, 5),
          exdates: const [CivilDate(2026, 12, 5)],
          rdates: const [CivilDate(2026, 12, 9)],
        ),
        const [CivilDate(2026, 12, 9)],
      );

      // 3. Real persistent storage roundtrip across repository restarts (SQLite via FFI when DLL built)
      final dbPath = '${tempDir.path}${Platform.pathSeparator}chrono_v2.db';
      final storage1 = createDefaultChronoStorage(bridge: liveBridge, dbPath: dbPath);
      expect(storage1.isPersistent, isTrue);

      final repo1 = ChronoRepository(storage: storage1, bridge: liveBridge);
      final added = repo1.addEntry(
        title: 'Persisted Monthly Board',
        date: const CivilDate(2026, 1, 15),
        kind: EntryKind.event,
        hour: 11,
        rrule: 'FREQ=MONTHLY;COUNT=4',
        exdates: const [CivilDate(2026, 2, 15)],
        rdates: const [CivilDate(2026, 2, 20)],
        notes: 'SQLite roundtrip',
      );
      repo1.savePreferredTheme(ChronoThemeId.neon);
      repo1.savePreferredFontScale(1.15);
      repo1.savePreferredWeekendDays({5, 6});
      repo1.savePreferredFirstDay(7);
      repo1.savePreferredAltCalendar(AltCalendarKind.hebrew);

      final impIcs = repo1.importFromIcs(
        'BEGIN:VCALENDAR\nBEGIN:VEVENT\nSUMMARY:ICS ExRdate\nDTSTART:20260601\nRRULE:FREQ=DAILY;COUNT=3\nEXDATE:20260602\nRDATE:20260610\nEND:VEVENT\nEND:VCALENDAR',
      );
      expect(impIcs, 1);
      expect(repo1.exportAsIcs(), contains('EXDATE;VALUE=DATE:20260602'));
      expect(repo1.exportAsIcs(), contains('RDATE;VALUE=DATE:20260610'));

      // Re-instantiate completely fresh storage + repository reading same DB on disk
      final storage2 = createDefaultChronoStorage(bridge: liveBridge, dbPath: dbPath);
      final repo2 = ChronoRepository(storage: storage2, bridge: liveBridge);
      expect(repo2.allEntries.any((e) => e.id == added.id && e.title == 'Persisted Monthly Board'), isTrue);
      expect(repo2.entriesForDate(const CivilDate(2026, 2, 15)).where((e) => e.title == 'Persisted Monthly Board'), isEmpty);
      expect(repo2.entriesForDate(const CivilDate(2026, 2, 20)).single.title, 'Persisted Monthly Board');
      expect(repo2.entriesForDate(const CivilDate(2026, 3, 15)).single.title, 'Persisted Monthly Board');
      expect(repo2.entriesForDate(const CivilDate(2026, 6, 3)).single.title, 'ICS ExRdate');
      expect(repo2.loadPreferredTheme(), ChronoThemeId.neon);
      expect(repo2.loadPreferredFontScale(), closeTo(1.15, 0.01));
      expect(repo2.loadPreferredWeekendDays(), {5, 6});
      expect(repo2.loadPreferredFirstDay(), 7);
      expect(repo2.loadPreferredAltCalendar(), AltCalendarKind.hebrew);

      repo2.toggleTaskCompleted(added.id);
      repo2.deleteEntry(added.id);
      final repo3 = ChronoRepository(
        storage: createDefaultChronoStorage(bridge: liveBridge, dbPath: dbPath),
        bridge: liveBridge,
      );
      expect(repo3.allEntries.any((e) => e.id == added.id), isFalse);

      // 4. Exercise JSON-file fallback adapter directly (cross-platform non-FFI safety)
      final jsonDbPath = '${tempDir.path}${Platform.pathSeparator}fallback_only.db';
      final jsonStore1 = IoChronoStorage(dbPath: jsonDbPath, bridge: unbundledBridge);
      // Force fallback coverage explicitly even if unbundledBridge fell back on system path
      jsonStore1.upsertRecord(added.toJson());
      jsonStore1.setPref('themeId', 'glass');
      expect(jsonStore1.loadRecords().any((r) => r['id'] == added.id), isTrue);
      expect(jsonStore1.loadPrefs()['themeId'], 'glass');
      jsonStore1.replaceRecords([added.toJson()]);
      jsonStore1.deleteRecord(added.id);
      expect(jsonStore1.loadRecords(), isEmpty);

      // 5. InMemoryChronoStorage direct contract coverage
      final mem = InMemoryChronoStorage();
      expect(mem.isPersistent, isFalse);
      expect(mem.backendLabel, 'memory');
      mem.upsertRecord({'id': 'm1'});
      mem.setPref('k', 'v');
      expect(mem.loadPrefs()['k'], 'v');
      mem.replaceRecords([{'id': 'm2'}]);
      expect(mem.loadRecords().single['id'], 'm2');
      mem.deleteRecord('m2');
      expect(mem.loadRecords(), isEmpty);
    } finally {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('Natural-language quick-add parser & 6 Regional Holiday Packs (US/IN/UK/EU/JP/ISO)', () {
    const anchor = CivilDate(2026, 12, 4); // Friday

    final p1 = ChronoNlParser.parse('Dentist tomorrow 2:30pm #personal @City Clinic !30m for 45m', anchor: anchor);
    expect(p1.title, 'Dentist');
    expect(p1.date, const CivilDate(2026, 12, 5));
    expect(p1.hour, 14);
    expect(p1.minute, 30);
    expect(p1.endHour, 15);
    expect(p1.endMinute, 15);
    expect(p1.category, 'personal');
    expect(p1.location, 'City Clinic');
    expect(p1.reminderMinutes, 30);

    final p2 = ChronoNlParser.parse('Sprint retro every 2 weeks on fri 10am #work', anchor: anchor);
    expect(p2.title, 'Sprint retro');
    expect(p2.hour, 10);
    expect(p2.rrule, 'FREQ=WEEKLY;INTERVAL=2;BYDAY=FR');
    expect(p2.category, 'work');

    final p3 = ChronoNlParser.parse('task: Deep Focus every weekday all day #focus !1h', anchor: anchor);
    expect(p3.kind, EntryKind.task);
    expect(p3.allDay, isTrue);
    expect(p3.category, 'focus');
    expect(p3.rrule, 'FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR');
    expect(p3.reminderMinutes, 60);

    final p4 = ChronoNlParser.parse('deadline: Q1 Filings dec 28 16:45', anchor: anchor);
    expect(p4.kind, EntryKind.deadline);
    expect(p4.date, const CivilDate(2026, 12, 28));
    expect(p4.hour, 16);
    expect(p4.minute, 45);

    // Regional holiday packs across all 6 regions
    expect(ChronoHolidayPacks.catalog.length, 6);
    for (final pack in ChronoHolidayPacks.catalog) {
      expect(ChronoHolidayPacks.holidaysForPackYear(pack.id, 2026), isNotEmpty);
    }
    expect(ChronoHolidayPacks.holidaysForPackYear('ISO', 2024).any((h) => h.date == const CivilDate(2024, 2, 29)), isTrue);
    expect(ChronoHolidayPacks.holidaysForPackYear('US', 2026).any((h) => h.name == 'Thanksgiving Day'), isTrue);
    expect(ChronoHolidayPacks.holidaysForPackYear('IN', 2026).any((h) => h.date == const CivilDate(2026, 8, 15)), isTrue);
    expect(ChronoHolidayPacks.holidaysForPackYear('JP', 2026).any((h) => h.date == const CivilDate(2026, 5, 5)), isTrue);

    final repo = ChronoRepository();
    repo.toggleHolidayPack('IN');
    expect(repo.loadEnabledHolidayPacks(), {'US', 'IN'});
    expect(repo.entriesForDate(const CivilDate(2026, 8, 15)).any((e) => e.isVirtualHoliday && e.title.contains('Independence Day')), isTrue);

    final nlEntry = repo.addQuickNaturalEntry('Team standup next mon 9:15am daily #health', anchor: anchor);
    expect(nlEntry.date, const CivilDate(2026, 12, 7));
    expect(nlEntry.hour, 9);
    expect(nlEntry.minute, 15);
    expect(nlEntry.rrule, 'FREQ=DAILY');
    expect(nlEntry.category, 'health');

    repo.skipOccurrence(nlEntry.id, const CivilDate(2026, 12, 8));
    expect(repo.entriesForDate(const CivilDate(2026, 12, 8)).any((e) => e.id == nlEntry.id), isFalse);
    expect(repo.entriesForDate(const CivilDate(2026, 12, 9)).any((e) => e.id == nlEntry.id), isTrue);
  });

  test('ChronoReminderEngine, ChronoFileService I/O & CalDavSyncEngine offline/error/success states', () async {
    final repo = ChronoRepository();
    final remEntry = repo.addEntry(
      title: 'Budget Sign-Off',
      date: const CivilDate(2026, 12, 4),
      kind: EntryKind.event,
      hour: 14,
      minute: 0,
      reminderMinutes: 30,
      location: 'Boardroom A',
    );
    final due = ChronoReminderEngine.evaluateDueReminders(
      repo: repo,
      now: DateTime(2026, 12, 4, 13, 35),
      dismissedKeys: repo.loadDismissedReminders(),
    );
    expect(due.single.entryId, remEntry.id);
    expect(due.single.formattedEventTime, '14:00');
    repo.dismissReminderKey(due.single.key);
    expect(
      ChronoReminderEngine.evaluateDueReminders(
        repo: repo,
        now: DateTime(2026, 12, 4, 13, 35),
        dismissedKeys: repo.loadDismissedReminders(),
      ),
      isEmpty,
    );

    // Cross-platform file export & import roundtrip
    final tmp = Directory.systemTemp.createTempSync('chrono_file_io_test_');
    try {
      final icsOut = await ChronoFileService.exportTextFile(
        filename: 'team_calendar.ics',
        content: repo.exportAsIcs(),
        directoryOverride: tmp.path,
      );
      expect(icsOut.ok, isTrue);
      final loaded = await ChronoFileService.importTextFile(filePath: icsOut.path);
      expect(loaded.ok, isTrue);
      expect(loaded.content, contains('Budget Sign-Off'));
      final missing = await ChronoFileService.importTextFile(filePath: '${tmp.path}/missing.ics');
      expect(missing.ok, isFalse);
      expect((await ChronoFileService.importTextFile(filePath: '')).ok, isFalse);
    } finally {
      tmp.deleteSync(recursive: true);
    }

    // CalDAV Sync states (disabled/idle, invalid URL, offline, 401 auth error, 207 success)
    expect(
      (await CalDavSyncEngine.sync(
        config: const CalDavConfig(enabled: false),
        repository: repo,
        transport: (_, _, _, _) async => const CalDavHttpResponse(statusCode: 207),
      ))
          .status,
      CalDavSyncStatus.idle,
    );
    expect(
      (await CalDavSyncEngine.sync(
        config: const CalDavConfig(enabled: true, serverUrl: 'ftp://invalid'),
        repository: repo,
        transport: (_, _, _, _) async => const CalDavHttpResponse(statusCode: 207),
      ))
          .status,
      CalDavSyncStatus.error,
    );
    expect(
      (await CalDavSyncEngine.sync(
        config: const CalDavConfig(enabled: true, serverUrl: 'https://caldav.example.com/u/'),
        repository: repo,
        transport: (_, _, _, _) async =>
            const CalDavHttpResponse(statusCode: 0, isOffline: true, error: 'DNS unreachable'),
      ))
          .status,
      CalDavSyncStatus.offline,
    );
    expect(
      (await CalDavSyncEngine.sync(
        config: const CalDavConfig(enabled: true, serverUrl: 'https://caldav.example.com/u/', username: 'alice'),
        password: 'secret-value',
        repository: repo,
        transport: (_, _, headers, _) async {
          expect(headers['Authorization'], startsWith('Basic '));
          return const CalDavHttpResponse(statusCode: 401);
        },
      ))
          .status,
      CalDavSyncStatus.error,
    );
    final okSync = await CalDavSyncEngine.sync(
      config: const CalDavConfig(enabled: true, serverUrl: 'https://caldav.example.com/u/'),
      repository: repo,
      transport: (_, _, _, _) async => const CalDavHttpResponse(
        statusCode: 207,
        body: 'BEGIN:VCALENDAR\nBEGIN:VEVENT\nSUMMARY:Remote CalDAV Sync\nDTSTART:20261229\nEND:VEVENT\nEND:VCALENDAR',
      ),
    );
    expect(okSync.status, CalDavSyncStatus.success);
    expect(okSync.importedCount, 1);
    expect(repo.entriesForDate(const CivilDate(2026, 12, 29)).any((e) => e.title == 'Remote CalDAV Sync'), isTrue);
  });

  test('All 8 Chrono themes satisfy WCAG AA (>=4.5:1) contrast, atmospheric gradients & distinct ThemeData', () {
    expect(ChronoThemes.catalog.length, 8);
    final seenNames = <String>{};
    for (final spec in ChronoThemes.catalog) {
      expect(seenNames.add(spec.name), isTrue);
      expect(spec.backgroundGradient.length, greaterThanOrEqualTo(3));
      expect(spec.tagline, isNotEmpty);

      final primaryOnSurface = ChronoThemes.contrastRatio(spec.textPrimary, spec.surface);
      final primaryOnCanvas = ChronoThemes.contrastRatio(spec.textPrimary, spec.canvas);
      final secondaryOnSurface = ChronoThemes.contrastRatio(spec.textSecondary, spec.surface);
      final onAccentRatio = ChronoThemes.contrastRatio(spec.onAccent, spec.accent);

      expect(primaryOnSurface, greaterThanOrEqualTo(4.5), reason: '${spec.name} primary/surface');
      expect(primaryOnCanvas, greaterThanOrEqualTo(4.5), reason: '${spec.name} primary/canvas');
      expect(secondaryOnSurface, greaterThanOrEqualTo(4.5), reason: '${spec.name} secondary/surface');
      expect(onAccentRatio, greaterThanOrEqualTo(4.5), reason: '${spec.name} onAccent/accent');

      final data = spec.toThemeData(fontScale: 1.1);
      expect(data.brightness, spec.brightness);
    }
  });

  test('Native loopback CalDAV transport and json fallback storage work without native DLL', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() async => server.close(force: true));
    server.listen((req) async {
      await req.drain<void>();
      req.response
        ..statusCode = 207
        ..write('BEGIN:VCALENDAR\nBEGIN:VEVENT\nSUMMARY:Loopback CalDAV\nDTSTART:20261231\nEND:VEVENT\nEND:VCALENDAR');
      await req.response.close();
    });

    final repo = ChronoRepository();
    final transport = createDefaultCalDavTransport();
    final syncRes = await CalDavSyncEngine.sync(
      config: CalDavConfig(
        enabled: true,
        serverUrl: 'http://${server.address.address}:${server.port}/cal/',
        username: 'tester',
      ),
      password: 'loopback-password',
      repository: repo,
      transport: transport,
    );
    expect(syncRes.status, CalDavSyncStatus.success);
    expect(syncRes.importedCount, 1);

    final offlineRes = await CalDavSyncEngine.sync(
      config: const CalDavConfig(enabled: true, serverUrl: 'http://127.0.0.1:1/cal/'),
      repository: repo,
      transport: transport,
    );
    expect(offlineRes.status, CalDavSyncStatus.offline);

    final tmp = await Directory.systemTemp.createTemp('chrono_json_fb_');
    addTearDown(() async => tmp.delete(recursive: true));
    final fallbackBridge = ChronoNativeBridge(libraryPath: '${tmp.path}/missing_lib.so');
    expect(fallbackBridge.isNativeLoaded, isFalse);
    final jsonStore = IoChronoStorage(dbPath: '${tmp.path}/chrono.db', bridge: fallbackBridge);
    expect(jsonStore.backendLabel, 'json-file');
    jsonStore.replaceRecords([
      {'id': 'fb-1', 'title': 'Fallback Event', 'date': '2026-12-31', 'kind': 'event'},
    ]);
    expect(jsonStore.loadRecords().length, 1);
    jsonStore.upsertRecord({'id': 'fb-2', 'title': 'Second', 'date': '2026-12-31', 'kind': 'task'});
    expect(jsonStore.loadRecords().length, 2);
    jsonStore.deleteRecord('fb-2');
    expect(jsonStore.loadRecords().length, 1);
    jsonStore.setPref('theme', 'Aurora');
    expect(jsonStore.loadPrefs()['theme'], 'Aurora');
  });
}
