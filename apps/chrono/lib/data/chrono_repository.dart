import 'dart:async';
import 'dart:convert';
import '../core/chrono_ffi.dart';
import '../core/chrono_notifier.dart';
import '../core/date_math.dart';
import '../core/holiday_packs.dart';
import '../core/nl_parser.dart';
import '../core/reminder_queue.dart';
import '../core/rrule_engine.dart';
import '../theme/chrono_themes.dart';
import 'caldav_adapter.dart';
import 'chrono_storage.dart';

enum EntryKind { event, task, deadline, milestone }

class ChronoCategorySpec {
  const ChronoCategorySpec({
    required this.id,
    required this.label,
    required this.colorValue,
  });

  final String id;
  final String label;
  final int colorValue;
}

class ChronoCategories {
  static const List<ChronoCategorySpec> catalog = [
    ChronoCategorySpec(id: 'work', label: 'Work', colorValue: 0xFF38BDF8),
    ChronoCategorySpec(id: 'personal', label: 'Personal', colorValue: 0xFFA855F7),
    ChronoCategorySpec(id: 'holidays', label: 'Holidays', colorValue: 0xFFF59E0B),
    ChronoCategorySpec(id: 'health', label: 'Health', colorValue: 0xFF10B981),
    ChronoCategorySpec(id: 'focus', label: 'Focus', colorValue: 0xFFE11D8F),
  ];

  static ChronoCategorySpec byId(String id) => catalog.firstWhere(
        (c) => c.id == id,
        orElse: () => catalog.first,
      );
}

class ChronoEntry {
  const ChronoEntry({
    required this.id,
    required this.title,
    required this.date,
    required this.kind,
    this.endDate,
    this.hour = 9,
    this.minute = 0,
    this.endHour = 10,
    this.endMinute = 0,
    this.allDay = false,
    this.category = 'work',
    this.location = '',
    this.reminderMinutes,
    this.rrule,
    this.exdates = const [],
    this.rdates = const [],
    this.completed = false,
    this.notes = '',
    this.isVirtualHoliday = false,
  });

  final String id;
  final String title;
  final CivilDate date;
  final CivilDate? endDate;
  final EntryKind kind;
  final int hour;
  final int minute;
  final int endHour;
  final int endMinute;
  final bool allDay;
  final String category;
  final String location;
  final int? reminderMinutes;
  final String? rrule;
  final List<CivilDate> exdates;
  final List<CivilDate> rdates;
  final bool completed;
  final String notes;
  final bool isVirtualHoliday;

  ChronoEntry copyWith({
    bool? completed,
    String? title,
    CivilDate? date,
    CivilDate? endDate,
    bool clearEndDate = false,
    EntryKind? kind,
    int? hour,
    int? minute,
    int? endHour,
    int? endMinute,
    bool? allDay,
    String? category,
    String? location,
    int? reminderMinutes,
    bool clearReminder = false,
    String? rrule,
    bool clearRrule = false,
    List<CivilDate>? exdates,
    List<CivilDate>? rdates,
    String? notes,
  }) {
    return ChronoEntry(
      id: id,
      title: title ?? this.title,
      date: date ?? this.date,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      kind: kind ?? this.kind,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      endHour: endHour ?? this.endHour,
      endMinute: endMinute ?? this.endMinute,
      allDay: allDay ?? this.allDay,
      category: category ?? this.category,
      location: location ?? this.location,
      reminderMinutes: clearReminder ? null : (reminderMinutes ?? this.reminderMinutes),
      rrule: clearRrule ? null : (rrule ?? this.rrule),
      exdates: exdates ?? this.exdates,
      rdates: rdates ?? this.rdates,
      completed: completed ?? this.completed,
      notes: notes ?? this.notes,
      isVirtualHoliday: isVirtualHoliday,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'date': date.toIso(),
        'endDate': endDate?.toIso(),
        'kind': kind.name,
        'hour': hour,
        'minute': minute,
        'endHour': endHour,
        'endMinute': endMinute,
        'allDay': allDay,
        'category': category,
        'location': location,
        'reminderMinutes': reminderMinutes,
        'rrule': rrule,
        'exdates': [for (final d in exdates) d.toIso()],
        'rdates': [for (final d in rdates) d.toIso()],
        'completed': completed,
        'notes': notes,
      };

  static List<CivilDate> _parseDateList(dynamic raw) {
    if (raw is! List) return const [];
    final out = <CivilDate>[];
    for (final item in raw) {
      final parsed = CivilDate.tryParseIso(item?.toString() ?? '');
      if (parsed != null) out.add(parsed);
    }
    return out;
  }

  static ChronoEntry? fromJson(Map<String, dynamic> j) {
    final parsedDate = CivilDate.tryParseIso(j['date']?.toString() ?? '');
    if (parsedDate == null) return null;
    final kindStr = j['kind']?.toString() ?? 'event';
    final kind = EntryKind.values.firstWhere(
      (k) => k.name == kindStr,
      orElse: () => EntryKind.event,
    );
    final hr = ((j['hour'] as num?)?.toInt() ?? 9).clamp(0, 23);
    return ChronoEntry(
      id: j['id']?.toString() ?? 'entry',
      title: j['title']?.toString() ?? 'Untitled',
      date: parsedDate,
      endDate: CivilDate.tryParseIso(j['endDate']?.toString() ?? ''),
      kind: kind,
      hour: hr,
      minute: ((j['minute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      endHour: ((j['endHour'] as num?)?.toInt() ?? ((hr + 1).clamp(0, 23))).clamp(0, 23),
      endMinute: ((j['endMinute'] as num?)?.toInt() ?? 0).clamp(0, 59),
      allDay: j['allDay'] == true,
      category: j['category']?.toString() ?? 'work',
      location: j['location']?.toString() ?? '',
      reminderMinutes: (j['reminderMinutes'] as num?)?.toInt(),
      rrule: j['rrule']?.toString(),
      exdates: _parseDateList(j['exdates']),
      rdates: _parseDateList(j['rdates']),
      completed: j['completed'] == true,
      notes: j['notes']?.toString() ?? '',
    );
  }
}

class ChronoRepository {
  ChronoRepository({
    ChronoStorageBackend? storage,
    ChronoNativeBridge? bridge,
    ChronoNotifier? notifier,
    bool seedDefaultsIfEmpty = true,
  })  : nativeBridge = bridge ?? ChronoNativeBridge(),
        notifier = notifier ?? createDefaultChronoNotifier(),
        _storage = storage ?? createDefaultChronoStorage(bridge: bridge) {
    _loadInitialState(seedDefaultsIfEmpty: seedDefaultsIfEmpty);
  }

  final ChronoNativeBridge nativeBridge;
  final ChronoNotifier notifier;
  final ChronoStorageBackend _storage;
  final List<ChronoEntry> _entries = [];
  final Map<String, String> _prefs = {};
  int _nextSeq = 1;

  ChronoStorageBackend get storage => _storage;
  List<ChronoEntry> get allEntries => List.unmodifiable(_entries);

  void _loadInitialState({required bool seedDefaultsIfEmpty}) {
    _prefs
      ..clear()
      ..addAll(_storage.loadPrefs());
    final saved = _storage.loadRecords();
    var maxSeq = 0;
    for (final raw in saved) {
      final entry = ChronoEntry.fromJson(raw);
      if (entry != null) {
        _entries.add(entry);
        if (entry.id.startsWith('ch-')) {
          final parsed = int.tryParse(entry.id.substring(3));
          if (parsed != null && parsed > maxSeq) maxSeq = parsed;
        }
      }
    }
    _nextSeq = maxSeq + 1;
    if (_entries.isEmpty && seedDefaultsIfEmpty) {
      _seedInitialMilestones();
    }
  }

  void _seedInitialMilestones() {
    addEntry(
      title: 'Project Milestone Review',
      date: const CivilDate(2026, 12, 4),
      kind: EntryKind.milestone,
      hour: 10,
      category: 'focus',
      notes: 'Stage 7 verification checkpoint',
    );
    addEntry(
      title: 'Weekly Team Sync',
      date: const CivilDate(2026, 12, 7),
      kind: EntryKind.event,
      hour: 14,
      category: 'work',
      rrule: 'FREQ=WEEKLY;COUNT=4',
    );
    addEntry(
      title: 'Submit Q4 Compliance Deadline',
      date: const CivilDate(2026, 12, 18),
      kind: EntryKind.deadline,
      hour: 17,
      category: 'personal',
    );
  }

  ChronoThemeId loadPreferredTheme() {
    final raw = _prefs['themeId'];
    return ChronoThemeId.values.firstWhere(
      (t) => t.name == raw,
      orElse: () => ChronoThemeId.aurora,
    );
  }

  void savePreferredTheme(ChronoThemeId id) {
    _prefs['themeId'] = id.name;
    _storage.setPref('themeId', id.name);
  }

  double loadPreferredFontScale() {
    final raw = double.tryParse(_prefs['fontScale'] ?? '');
    if (raw == null) return 1.0;
    return raw.clamp(0.85, 1.45);
  }

  void savePreferredFontScale(double scale) {
    final s = scale.clamp(0.85, 1.45).toStringAsFixed(2);
    _prefs['fontScale'] = s;
    _storage.setPref('fontScale', s);
  }

  Set<int> loadPreferredWeekendDays() {
    final raw = _prefs['weekendDays'];
    if (raw == null || raw.isEmpty) return {6, 7};
    final out = <int>{};
    for (final tok in raw.split(',')) {
      final d = int.tryParse(tok.trim());
      if (d != null && d >= 1 && d <= 7) out.add(d);
    }
    return out.isEmpty ? {6, 7} : out;
  }

  void savePreferredWeekendDays(Set<int> days) {
    final sorted = days.toList()..sort();
    final encoded = sorted.join(',');
    _prefs['weekendDays'] = encoded;
    _storage.setPref('weekendDays', encoded);
  }

  int loadPreferredFirstDay() {
    final parsed = int.tryParse(_prefs['firstDayOfWeek'] ?? '');
    if (parsed == null || parsed < 1 || parsed > 7) return 1;
    return parsed;
  }

  void savePreferredFirstDay(int day) {
    final clamped = day.clamp(1, 7).toString();
    _prefs['firstDayOfWeek'] = clamped;
    _storage.setPref('firstDayOfWeek', clamped);
  }

  AltCalendarKind loadPreferredAltCalendar() {
    final raw = _prefs['altCalendar'];
    return AltCalendarKind.values.firstWhere(
      (c) => c.name == raw,
      orElse: () => AltCalendarKind.iso8601,
    );
  }

  void savePreferredAltCalendar(AltCalendarKind kind) {
    _prefs['altCalendar'] = kind.name;
    _storage.setPref('altCalendar', kind.name);
  }

  Set<String> loadEnabledHolidayPacks() {
    final raw = _prefs['holidayPacks'];
    if (raw == null) return {'US'};
    if (raw.trim().isEmpty) return <String>{};
    return raw
        .split(',')
        .map((e) => e.trim().toUpperCase())
        .where((e) => e.isNotEmpty)
        .toSet();
  }

  void saveEnabledHolidayPacks(Set<String> packs) {
    final sorted = packs.map((e) => e.toUpperCase()).toList()..sort();
    final encoded = sorted.join(',');
    _prefs['holidayPacks'] = encoded;
    _storage.setPref('holidayPacks', encoded);
  }

  void toggleHolidayPack(String packId) {
    final current = loadEnabledHolidayPacks();
    final upper = packId.toUpperCase();
    if (current.contains(upper)) {
      current.remove(upper);
    } else {
      current.add(upper);
    }
    saveEnabledHolidayPacks(current);
  }

  Set<String> loadDismissedReminders() {
    final raw = _prefs['dismissedReminders'];
    if (raw == null || raw.isEmpty) return <String>{};
    return raw.split('|').where((e) => e.isNotEmpty).toSet();
  }

  void dismissReminderKey(String key) {
    final set = loadDismissedReminders()..add(key);
    final encoded = set.join('|');
    _prefs['dismissedReminders'] = encoded;
    _storage.setPref('dismissedReminders', encoded);
  }

  CalDavConfig loadCalDavConfig() => CalDavConfig.fromJsonStr(_prefs['caldavConfig']);

  void saveCalDavConfig(CalDavConfig config) {
    final encoded = jsonEncode(config.toJson());
    _prefs['caldavConfig'] = encoded;
    _storage.setPref('caldavConfig', encoded);
  }

  Set<CivilDate> holidayDateSetForYears(int startYear, int endYear) =>
      ChronoHolidayPacks.holidayDateSetForYears(startYear, endYear, loadEnabledHolidayPacks());

  ChronoEntry addEntry({
    required String title,
    required CivilDate date,
    required EntryKind kind,
    CivilDate? endDate,
    int hour = 9,
    int minute = 0,
    int? endHour,
    int endMinute = 0,
    bool allDay = false,
    String category = 'work',
    String location = '',
    int? reminderMinutes,
    String? rrule,
    List<CivilDate> exdates = const [],
    List<CivilDate> rdates = const [],
    String notes = '',
  }) {
    final clampedHour = hour.clamp(0, 23);
    final entry = ChronoEntry(
      id: 'ch-${_nextSeq++}',
      title: title.trim().isEmpty ? 'Untitled' : title.trim(),
      date: date,
      endDate: endDate,
      kind: kind,
      hour: clampedHour,
      minute: minute.clamp(0, 59),
      endHour: (endHour ?? (clampedHour + 1).clamp(0, 23)).clamp(0, 23),
      endMinute: endMinute.clamp(0, 59),
      allDay: allDay,
      category: category,
      location: location.trim(),
      reminderMinutes: reminderMinutes,
      rrule: rrule,
      exdates: List.unmodifiable(exdates),
      rdates: List.unmodifiable(rdates),
      notes: notes,
    );
    _entries.add(entry);
    _storage.upsertRecord(entry.toJson());
    unawaited(
      ChronoReminderEngine.syncEntryNotifications(repo: this, entry: entry, notifier: notifier),
    );
    return entry;
  }

  ChronoEntry addQuickNaturalEntry(String rawText, {required CivilDate anchor}) {
    final parsed = ChronoNlParser.parse(rawText, anchor: anchor);
    return addEntry(
      title: parsed.title,
      date: parsed.date,
      kind: parsed.kind,
      hour: parsed.hour,
      minute: parsed.minute,
      endHour: parsed.endHour,
      endMinute: parsed.endMinute,
      allDay: parsed.allDay,
      category: parsed.category,
      location: parsed.location,
      reminderMinutes: parsed.reminderMinutes,
      rrule: parsed.rrule,
    );
  }

  void updateEntry(ChronoEntry updated) {
    if (updated.isVirtualHoliday) return;
    final idx = _entries.indexWhere((e) => e.id == updated.id);
    if (idx >= 0) {
      _entries[idx] = updated;
      _storage.upsertRecord(updated.toJson());
      unawaited(
        ChronoReminderEngine.syncEntryNotifications(repo: this, entry: updated, notifier: notifier),
      );
    }
  }

  void skipOccurrence(String entryId, CivilDate occurrenceDate) {
    final idx = _entries.indexWhere((e) => e.id == entryId);
    if (idx < 0) return;
    final current = _entries[idx];
    if (current.exdates.contains(occurrenceDate)) return;
    final updated = current.copyWith(exdates: [...current.exdates, occurrenceDate]);
    _entries[idx] = updated;
    _storage.upsertRecord(updated.toJson());
    unawaited(
      ChronoReminderEngine.syncEntryNotifications(repo: this, entry: updated, notifier: notifier),
    );
  }

  void toggleTaskCompleted(String id) {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx >= 0) {
      final updated = _entries[idx].copyWith(completed: !_entries[idx].completed);
      _entries[idx] = updated;
      _storage.upsertRecord(updated.toJson());
      unawaited(
        ChronoReminderEngine.syncEntryNotifications(repo: this, entry: updated, notifier: notifier),
      );
    }
  }

  void deleteEntry(String id) {
    _entries.removeWhere((e) => e.id == id);
    _storage.deleteRecord(id);
    unawaited(ChronoReminderEngine.cancelEntryNotifications(id, notifier));
  }

  List<CivilDate> expandEntryOccurrences(ChronoEntry e, {int maxInstances = 250}) {
    if (e.rrule == null && e.exdates.isEmpty && e.rdates.isEmpty) {
      return [e.date];
    }
    return ChronoRRuleEngine.expandOccurrences(
      dtstart: e.date,
      rrule: e.rrule,
      exdates: e.exdates,
      rdates: e.rdates,
      maxInstances: maxInstances,
      bridge: nativeBridge,
    );
  }

  List<ChronoEntry> entriesForDate(CivilDate date, {bool includeHolidays = true}) {
    final results = <ChronoEntry>[];
    for (final e in _entries) {
      final occurrences = expandEntryOccurrences(e);
      if (occurrences.contains(date)) {
        results.add(e.date == date ? e : e.copyWith(date: date));
      } else if (e.rrule == null &&
          e.endDate != null &&
          date.compareTo(e.date) >= 0 &&
          date.compareTo(e.endDate!) <= 0 &&
          !e.exdates.contains(date)) {
        results.add(e.copyWith(date: date));
      }
    }
    if (includeHolidays) {
      final holidays = ChronoHolidayPacks.holidaysForDate(date, loadEnabledHolidayPacks());
      for (final h in holidays) {
        results.add(ChronoEntry(
          id: 'hol-${h.packId}-${h.date.toIso()}',
          title: '${h.name} (${h.packId})',
          date: h.date,
          kind: EntryKind.milestone,
          allDay: true,
          category: 'holidays',
          isVirtualHoliday: true,
        ));
      }
    }
    return results;
  }

  List<ChronoEntry> searchEntries(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return allEntries;
    return _entries
        .where((e) =>
            e.title.toLowerCase().contains(q) ||
            e.date.toIso().contains(q) ||
            e.kind.name.contains(q) ||
            e.category.toLowerCase().contains(q) ||
            e.location.toLowerCase().contains(q))
        .toList();
  }

  static String _formatCompactDate(CivilDate d) {
    final y = d.year.abs().toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y$m$day';
  }

  String exportAsIcs() {
    final buf = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//universal-apps//Chrono//EN');
    for (final e in _entries) {
      buf
        ..writeln('BEGIN:VEVENT')
        ..writeln('UID:${e.id}')
        ..writeln('SUMMARY:${e.title.replaceAll(',', '\\,')}')
        ..writeln('CATEGORIES:${e.category.toUpperCase()}')
        ..writeln('DTSTART;VALUE=DATE:${_formatCompactDate(e.date)}');
      if (e.endDate != null) buf.writeln('DTEND;VALUE=DATE:${_formatCompactDate(e.endDate!)}');
      if (e.location.isNotEmpty) buf.writeln('LOCATION:${e.location.replaceAll(',', '\\,')}');
      if (e.rrule != null) buf.writeln('RRULE:${e.rrule}');
      if (e.exdates.isNotEmpty) {
        buf.writeln('EXDATE;VALUE=DATE:${e.exdates.map(_formatCompactDate).join(',')}');
      }
      if (e.rdates.isNotEmpty) {
        buf.writeln('RDATE;VALUE=DATE:${e.rdates.map(_formatCompactDate).join(',')}');
      }
      buf.writeln('END:VEVENT');
    }
    buf.writeln('END:VCALENDAR');
    return buf.toString();
  }

  String exportAsJson() => jsonEncode(_entries.map((e) => e.toJson()).toList());

  String exportAsCsv() {
    final buf = StringBuffer()..writeln('id,date,kind,category,completed,title');
    for (final e in _entries) {
      final safeTitle = e.title.replaceAll('"', '""');
      buf.writeln('${e.id},${e.date.toIso()},${e.kind.name},${e.category},${e.completed},"$safeTitle"');
    }
    return buf.toString();
  }

  int importFromIcs(String rawIcs) {
    final lines = rawIcs.replaceAll('\r\n', '\n').split('\n');
    String? summary;
    CivilDate? dtstart;
    CivilDate? dtend;
    String? rrule;
    var location = '';
    var category = 'work';
    var exdates = <CivilDate>[];
    var rdates = <CivilDate>[];
    var inEvent = false;
    var imported = 0;

    for (final line in lines) {
      if (line.trim() == 'BEGIN:VEVENT') {
        inEvent = true;
        summary = null;
        dtstart = null;
        dtend = null;
        rrule = null;
        location = '';
        category = 'work';
        exdates = <CivilDate>[];
        rdates = <CivilDate>[];
      } else if (line.trim() == 'END:VEVENT') {
        if (inEvent && dtstart != null) {
          addEntry(
            title: summary ?? 'Imported Event',
            date: dtstart,
            endDate: dtend,
            kind: EntryKind.event,
            category: category,
            location: location,
            rrule: rrule,
            exdates: exdates,
            rdates: rdates,
          );
          imported += 1;
        }
        inEvent = false;
      } else if (inEvent) {
        final idx = line.indexOf(':');
        if (idx <= 0) continue;
        final key = line.substring(0, idx).split(';').first.trim().toUpperCase();
        final val = line.substring(idx + 1).trim();
        if (key == 'SUMMARY') summary = val.replaceAll('\\,', ',');
        if (key == 'LOCATION') location = val.replaceAll('\\,', ',');
        if (key == 'CATEGORIES') {
          final lower = val.split(',').first.trim().toLowerCase();
          if (ChronoCategories.catalog.any((c) => c.id == lower)) category = lower;
        }
        if (key == 'RRULE') rrule = val;
        if (key == 'DTSTART') {
          final cd = ChronoRRuleEngine.parseCompactDate(val);
          if (cd != null) dtstart = cd;
        }
        if (key == 'DTEND') {
          final cd = ChronoRRuleEngine.parseCompactDate(val);
          if (cd != null) dtend = cd;
        }
        if (key == 'EXDATE') {
          for (final tok in val.split(',')) {
            final cd = ChronoRRuleEngine.parseCompactDate(tok);
            if (cd != null) exdates.add(cd);
          }
        }
        if (key == 'RDATE') {
          for (final tok in val.split(',')) {
            final cd = ChronoRRuleEngine.parseCompactDate(tok);
            if (cd != null) rdates.add(cd);
          }
        }
      }
    }
    return imported;
  }

  int restoreFromJsonBackup(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! List) return 0;
    final restored = <ChronoEntry>[];
    for (final item in decoded) {
      if (item is Map<String, dynamic>) {
        final entry = ChronoEntry.fromJson(item);
        if (entry != null) restored.add(entry);
      }
    }
    _entries
      ..clear()
      ..addAll(restored);
    _storage.replaceRecords([for (final e in restored) e.toJson()]);
    return restored.length;
  }
}
