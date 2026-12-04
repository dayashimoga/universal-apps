import 'dart:convert';
import '../core/chrono_ffi.dart';
import '../core/date_math.dart';

enum EntryKind { event, task, deadline, milestone }

class ChronoEntry {
  const ChronoEntry({
    required this.id,
    required this.title,
    required this.date,
    required this.kind,
    this.hour = 9,
    this.rrule,
    this.completed = false,
    this.notes = '',
  });

  final String id;
  final String title;
  final CivilDate date;
  final EntryKind kind;
  final int hour;
  final String? rrule;
  final bool completed;
  final String notes;

  ChronoEntry copyWith({bool? completed, String? title, CivilDate? date, String? rrule}) {
    return ChronoEntry(
      id: id,
      title: title ?? this.title,
      date: date ?? this.date,
      kind: kind,
      hour: hour,
      rrule: rrule ?? this.rrule,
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
        'completed': completed,
        'notes': notes,
      };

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
      completed: j['completed'] == true,
      notes: j['notes']?.toString() ?? '',
    );
  }
}

class ChronoRepository {
  ChronoRepository() {
    _seedInitialMilestones();
  }

  final ChronoNativeBridge nativeBridge = ChronoNativeBridge();
  final List<ChronoEntry> _entries = [];
  int _nextSeq = 1;

  List<ChronoEntry> get allEntries => List.unmodifiable(_entries);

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

  ChronoEntry addEntry({
    required String title,
    required CivilDate date,
    required EntryKind kind,
    int hour = 9,
    String? rrule,
    String notes = '',
  }) {
    final entry = ChronoEntry(
      id: 'ch-${_nextSeq++}',
      title: title.trim().isEmpty ? 'Untitled' : title.trim(),
      date: date,
      kind: kind,
      hour: hour.clamp(0, 23),
      rrule: rrule,
      notes: notes,
    );
    _entries.add(entry);
    return entry;
  }

  void toggleTaskCompleted(String id) {
    final idx = _entries.indexWhere((e) => e.id == id);
    if (idx >= 0) {
      _entries[idx] = _entries[idx].copyWith(completed: !_entries[idx].completed);
    }
  }

  void deleteEntry(String id) => _entries.removeWhere((e) => e.id == id);

  List<ChronoEntry> entriesForDate(CivilDate date) {
    final results = <ChronoEntry>[];
    for (final e in _entries) {
      if (e.date == date) {
        results.add(e);
      } else if (e.rrule != null && e.rrule!.contains('FREQ=WEEKLY')) {
        final diff = ChronoMath.toJdn(date) - ChronoMath.toJdn(e.date);
        if (diff > 0 && diff % 7 == 0 && diff <= 28) {
          results.add(e.copyWith(date: date));
        }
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

  String exportAsIcs() {
    final buf = StringBuffer()
      ..writeln('BEGIN:VCALENDAR')
      ..writeln('VERSION:2.0')
      ..writeln('PRODID:-//universal-apps//Chrono//EN');
    for (final e in _entries) {
      final y = e.date.year.abs().toString().padLeft(4, '0');
      final m = e.date.month.toString().padLeft(2, '0');
      final d = e.date.day.toString().padLeft(2, '0');
      buf
        ..writeln('BEGIN:VEVENT')
        ..writeln('UID:${e.id}')
        ..writeln('SUMMARY:${e.title.replaceAll(',', '\\,')}')
        ..writeln('DTSTART;VALUE=DATE:$y$m$d');
      if (e.rrule != null) buf.writeln('RRULE:${e.rrule}');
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
    var inEvent = false;
    var imported = 0;

    for (final line in lines) {
      if (line.trim() == 'BEGIN:VEVENT') {
        inEvent = true;
        summary = null;
        dtstart = null;
        rrule = null;
      } else if (line.trim() == 'END:VEVENT') {
        if (inEvent && dtstart != null) {
          addEntry(
            title: summary ?? 'Imported Event',
            date: dtstart,
            kind: EntryKind.event,
            rrule: rrule,
          );
          imported += 1;
        }
        inEvent = false;
      } else if (inEvent) {
        final idx = line.indexOf(':');
        if (idx <= 0) continue;
        final key = line.substring(0, idx).split(';').first;
        final val = line.substring(idx + 1).trim();
        if (key == 'SUMMARY') summary = val.replaceAll('\\,', ',');
        if (key == 'RRULE') rrule = val;
        if (key == 'DTSTART') {
          final clean = val.split('T').first.replaceAll('-', '');
          if (clean.length >= 8) {
            final y = int.tryParse(clean.substring(0, 4));
            final m = int.tryParse(clean.substring(4, 6));
            final d = int.tryParse(clean.substring(6, 8));
            if (y != null && m != null && d != null) {
              final cd = CivilDate(y, m, d);
              if (ChronoMath.isValidGregorian(cd)) dtstart = cd;
            }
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
    return restored.length;
  }
}
