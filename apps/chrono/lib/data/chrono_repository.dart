import 'dart:convert';
import '../core/chrono_ffi.dart';
import '../core/date_math.dart';
import '../core/rrule_engine.dart';
import '../theme/chrono_themes.dart';
import 'chrono_storage.dart';

enum EntryKind { event, task, deadline, milestone }

class ChronoEntry {
  const ChronoEntry({
    required this.id,
    required this.title,
    required this.date,
    required this.kind,
    this.hour = 9,
    this.rrule,
    this.exdates = const [],
    this.rdates = const [],
    this.completed = false,
    this.notes = '',
  });

  final String id;
  final String title;
  final CivilDate date;
  final EntryKind kind;
  final int hour;
  final String? rrule;
  final List<CivilDate> exdates;
  final List<CivilDate> rdates;
  final bool completed;
  final String notes;

  ChronoEntry copyWith({
    bool? completed,
    String? title,
    CivilDate? date,
    String? rrule,
    List<CivilDate>? exdates,
    List<CivilDate>? rdates,
  }) {
    return ChronoEntry(
      id: id,
      title: title ?? this.title,
      date: date ?? this.date,
      kind: kind,
      hour: hour,
      rrule: rrule ?? this.rrule,
      exdates: exdates ?? this.exdates,
      rdates: rdates ?? this.rdates,
      completed: completed ?? this.completed,
      notes: notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'date': date.toIso(),
        'kind': kind.name,
        'hour': hour,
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
    return ChronoEntry(
      id: j['id']?.toString() ?? 'entry',
      title: j['title']?.toString() ?? 'Untitled',
      date: parsedDate,
      kind: kind,
      hour: (j['hour'] as num?)?.toInt() ?? 9,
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
    bool seedDefaultsIfEmpty = true,
  })  : nativeBridge = bridge ?? ChronoNativeBridge(),
        _storage = storage ?? createDefaultChronoStorage(bridge: bridge) {
    _loadInitialState(seedDefaultsIfEmpty: seedDefaultsIfEmpty);
  }

  final ChronoNativeBridge nativeBridge;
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
      notes: 'Stage 7 verification checkpoint',
    );
    addEntry(
      title: 'Weekly Team Sync',
      date: const CivilDate(2026, 12, 7),
      kind: EntryKind.event,
      hour: 14,
      rrule: 'FREQ=WEEKLY;COUNT=4',
    );
    addEntry(
      title: 'Submit Q4 Compliance Deadline',
      date: const CivilDate(2026, 12, 18),
      kind: EntryKind.deadline,
      hour: 17,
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

  ChronoEntry addEntry({
    required String title,
    required CivilDate date,
    required EntryKind kind,
    int hour = 9,
    String? rrule,
    List<CivilDate> exdates = const [],
    List<CivilDate> rdates = const [],
    String notes = '',
  }) {
    final entry = ChronoEntry(
      id: 'ch-${_nextSeq++}',
      title: title.trim().isEmpty ? 'Untitled' : title.trim(),
      date: date,
      kind: kind,
      hour: hour.clamp(0, 23),
      rrule: rrule,
      exdates: List.unmodifiable(exdates),
      rdates: List.unmodifiable(rdates),
      notes: notes,
    );
    _entries.add(entry);
    _storage.upsertRecord(entry.toJson());
    return entry;
  }

  void toggleTaskCompleted(String id) {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx >= 0) {
      final updated = _entries[idx].copyWith(completed: !_entries[idx].completed);
      _entries[idx] = updated;
      _storage.upsertRecord(updated.toJson());
    }
  }

  void deleteEntry(String id) {
    _entries.removeWhere((e) => e.id == id);
    _storage.deleteRecord(id);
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

  List<ChronoEntry> entriesForDate(CivilDate date) {
    final results = <ChronoEntry>[];
    for (final e in _entries) {
      final occurrences = expandEntryOccurrences(e);
      if (occurrences.contains(date)) {
        results.add(e.date == date ? e : e.copyWith(date: date));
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
            e.kind.name.contains(q))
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
        ..writeln('DTSTART;VALUE=DATE:${_formatCompactDate(e.date)}');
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
    final buf = StringBuffer()..writeln('id,date,kind,completed,title');
    for (final e in _entries) {
      final safeTitle = e.title.replaceAll('"', '""');
      buf.writeln('${e.id},${e.date.toIso()},${e.kind.name},${e.completed},"$safeTitle"');
    }
    return buf.toString();
  }

  int importFromIcs(String rawIcs) {
    final lines = rawIcs.replaceAll('\r\n', '\n').split('\n');
    String? summary;
    CivilDate? dtstart;
    String? rrule;
    var exdates = <CivilDate>[];
    var rdates = <CivilDate>[];
    var inEvent = false;
    var imported = 0;

    for (final line in lines) {
      if (line.trim() == 'BEGIN:VEVENT') {
        inEvent = true;
        summary = null;
        dtstart = null;
        rrule = null;
        exdates = <CivilDate>[];
        rdates = <CivilDate>[];
      } else if (line.trim() == 'END:VEVENT') {
        if (inEvent && dtstart != null) {
          addEntry(
            title: summary ?? 'Imported Event',
            date: dtstart,
            kind: EntryKind.event,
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
        if (key == 'RRULE') rrule = val;
        if (key == 'DTSTART') {
          final cd = ChronoRRuleEngine.parseCompactDate(val);
          if (cd != null) dtstart = cd;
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
