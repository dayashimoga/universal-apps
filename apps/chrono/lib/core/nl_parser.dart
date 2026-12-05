import '../data/chrono_repository.dart';
import 'date_math.dart';

class ParsedNaturalEntry {
  const ParsedNaturalEntry({
    required this.title,
    required this.date,
    required this.kind,
    required this.category,
    required this.hour,
    required this.minute,
    required this.endHour,
    required this.endMinute,
    required this.allDay,
    this.rrule,
    this.location = '',
    this.reminderMinutes,
  });

  final String title;
  final CivilDate date;
  final EntryKind kind;
  final String category;
  final int hour;
  final int minute;
  final int endHour;
  final int endMinute;
  final bool allDay;
  final String? rrule;
  final String location;
  final int? reminderMinutes;
}

class ChronoNlParser {
  static const Map<String, int> _weekdayMap = {
    'mon': 1,
    'monday': 1,
    'tue': 2,
    'tues': 2,
    'tuesday': 2,
    'wed': 3,
    'wednesday': 3,
    'thu': 4,
    'thur': 4,
    'thurs': 4,
    'thursday': 4,
    'fri': 5,
    'friday': 5,
    'sat': 6,
    'saturday': 6,
    'sun': 7,
    'sunday': 7,
  };

  static const List<String> _icsWeekdays = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

  static const Map<String, int> _monthMap = {
    'jan': 1,
    'january': 1,
    'feb': 2,
    'february': 2,
    'mar': 3,
    'march': 3,
    'apr': 4,
    'april': 4,
    'may': 5,
    'jun': 6,
    'june': 6,
    'jul': 7,
    'july': 7,
    'aug': 8,
    'august': 8,
    'sep': 9,
    'sept': 9,
    'september': 9,
    'oct': 10,
    'october': 10,
    'nov': 11,
    'november': 11,
    'dec': 12,
    'december': 12,
  };

  static ParsedNaturalEntry parse(String raw, {required CivilDate anchor}) {
    var working = raw.trim();
    var kind = EntryKind.event;
    var category = 'work';
    var location = '';
    var date = anchor;
    var hour = 9;
    var minute = 0;
    var durationMinutes = 60;
    var allDay = false;
    var explicitTime = false;
    String? rrule;
    int? reminderMinutes;

    // 1. Kind prefixes ("task:", "todo:", "deadline:", "milestone:")
    final kindPrefix = RegExp(r'^(task|todo|deadline|milestone)\s*:\s*', caseSensitive: false);
    final km = kindPrefix.firstMatch(working);
    if (km != null) {
      final token = km.group(1)!.toLowerCase();
      kind = switch (token) {
        'task' || 'todo' => EntryKind.task,
        'deadline' => EntryKind.deadline,
        'milestone' => EntryKind.milestone,
        _ => EntryKind.event,
      };
      working = working.replaceFirst(kindPrefix, '');
    }

    // 2. Category tags (#personal, #work, #health, #focus, #holidays)
    final catMatch = RegExp(r'#([a-zA-Z0-9_-]+)').firstMatch(working);
    if (catMatch != null) {
      final tag = catMatch.group(1)!.toLowerCase();
      category = switch (tag) {
        'personal' || 'home' || 'family' => 'personal',
        'holiday' || 'holidays' => 'holidays',
        'health' || 'fitness' || 'medical' => 'health',
        'focus' || 'deep' || 'study' => 'focus',
        _ => 'work',
      };
      working = working.replaceFirst(catMatch.group(0)!, '');
    }

    // 3. Reminder shorthand ("!10m", "!30m", "!1h")
    final remMatch = RegExp(r'!(\d+)\s*(m|h)\b', caseSensitive: false).firstMatch(working);
    if (remMatch != null) {
      final val = int.parse(remMatch.group(1)!);
      reminderMinutes = remMatch.group(2)!.toLowerCase() == 'h' ? val * 60 : val;
      working = working.replaceFirst(remMatch.group(0)!, '');
    }

    // 4. All-day flag
    final allDayRx = RegExp(r'\ball[-\s]?day\b', caseSensitive: false);
    if (allDayRx.hasMatch(working)) {
      allDay = true;
      working = working.replaceAll(allDayRx, '');
    }

    // 6. Recurrence patterns ("every 2 weeks on fri", "every weekday", "every day", "daily", etc.)
    final everyIntervalOnDay = RegExp(
      r'\bevery\s+(\d+)\s+(days?|weeks?|months?|years?)(?:\s+on\s+([a-z]+))?\b',
      caseSensitive: false,
    ).firstMatch(working);
    if (everyIntervalOnDay != null) {
      final interval = int.parse(everyIntervalOnDay.group(1)!).clamp(1, 52);
      final unit = everyIntervalOnDay.group(2)!.toLowerCase();
      final dayTok = everyIntervalOnDay.group(3)?.toLowerCase();
      final freq = unit.startsWith('day')
          ? 'DAILY'
          : unit.startsWith('week')
              ? 'WEEKLY'
              : unit.startsWith('month')
                  ? 'MONTHLY'
                  : 'YEARLY';
      final dayIso = dayTok != null ? _weekdayMap[dayTok] : null;
      final byDayPart = (freq == 'WEEKLY' && dayIso != null)
          ? ';BYDAY=${_icsWeekdays[dayIso - 1]}'
          : '';
      rrule = 'FREQ=$freq;INTERVAL=$interval$byDayPart';
      if (dayIso != null) {
        date = _nextOrSameWeekday(anchor, dayIso);
      }
      working = working.replaceFirst(everyIntervalOnDay.group(0)!, '');
    } else {
      final everySimple = RegExp(
        r'\b(?:every\s+(weekday|day|week|month|year)|daily|weekly|monthly|yearly)\b',
        caseSensitive: false,
      ).firstMatch(working);
      if (everySimple != null) {
        final full = everySimple.group(0)!.toLowerCase();
        final sub = (everySimple.group(1) ?? full).toLowerCase();
        rrule = switch (sub) {
          'weekday' => 'FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR',
          'day' || 'daily' => 'FREQ=DAILY',
          'week' || 'weekly' => 'FREQ=WEEKLY',
          'month' || 'monthly' => 'FREQ=MONTHLY',
          'year' || 'yearly' => 'FREQ=YEARLY',
          _ => null,
        };
        working = working.replaceFirst(everySimple.group(0)!, '');
      }
    }

    // 7. Relative & explicit dates
    final isoRx = RegExp(r'\b(\d{4}-\d{2}-\d{2})\b');
    final isoMatch = isoRx.firstMatch(working);
    if (isoMatch != null) {
      final parsed = CivilDate.tryParseIso(isoMatch.group(1)!);
      if (parsed != null) {
        date = parsed;
        working = working.replaceFirst(isoMatch.group(0)!, '');
      }
    } else if (RegExp(r'\b(tomorrow|tmr)\b', caseSensitive: false).hasMatch(working)) {
      date = ChronoMath.addCalendarDelta(anchor, const CalendarDelta(days: 1));
      working = working.replaceFirst(RegExp(r'\b(tomorrow|tmr)\b', caseSensitive: false), '');
    } else if (RegExp(r'\btoday\b', caseSensitive: false).hasMatch(working)) {
      date = anchor;
      working = working.replaceFirst(RegExp(r'\btoday\b', caseSensitive: false), '');
    } else if (RegExp(r'\byesterday\b', caseSensitive: false).hasMatch(working)) {
      date = ChronoMath.addCalendarDelta(anchor, const CalendarDelta(days: -1));
      working = working.replaceFirst(RegExp(r'\byesterday\b', caseSensitive: false), '');
    } else {
      final inDays = RegExp(r'\bin\s+(\d+)\s+days?\b', caseSensitive: false).firstMatch(working);
      if (inDays != null) {
        date = ChronoMath.addCalendarDelta(anchor, CalendarDelta(days: int.parse(inDays.group(1)!)));
        working = working.replaceFirst(inDays.group(0)!, '');
      } else {
        final nextWknd = RegExp(
          r'\b(?:(next|on)\s+)?(monday|mon|tuesday|tues|tue|wednesday|wed|thursday|thurs|thur|thu|friday|fri|saturday|sat|sunday|sun)\b',
          caseSensitive: false,
        ).firstMatch(working);
        if (nextWknd != null) {
          final isNext = nextWknd.group(1)?.toLowerCase() == 'next';
          final dow = _weekdayMap[nextWknd.group(2)!.toLowerCase()]!;
          date = _nextOrSameWeekday(anchor, dow, forceNextWeekIfSame: isNext);
          working = working.replaceFirst(nextWknd.group(0)!, '');
        } else {
          final monDay = RegExp(
            r'\b(jan|january|feb|february|mar|march|apr|april|may|jun|june|jul|july|aug|august|sep|sept|september|oct|october|nov|november|dec|december)\s+(\d{1,2})\b',
            caseSensitive: false,
          ).firstMatch(working);
          if (monDay != null) {
            final mo = _monthMap[monDay.group(1)!.toLowerCase()]!;
            final dy = int.parse(monDay.group(2)!);
            final candidate = CivilDate(anchor.year, mo, dy);
            if (ChronoMath.isValidGregorian(candidate)) {
              date = candidate;
              working = working.replaceFirst(monDay.group(0)!, '');
            }
          }
        }
      }
    }

    // 8. Time & duration parsing ("2:30pm", "10am", "14:15", "for 45m", "for 2h")
    final durRx = RegExp(r'\bfor\s+(\d+)\s*(m|min|mins|h|hr|hrs)\b', caseSensitive: false);
    final durMatch = durRx.firstMatch(working);
    if (durMatch != null) {
      final n = int.parse(durMatch.group(1)!);
      final u = durMatch.group(2)!.toLowerCase();
      durationMinutes = (u.startsWith('h') ? n * 60 : n).clamp(15, 720);
      working = working.replaceFirst(durMatch.group(0)!, '');
    }

    final timeRx = RegExp(
      r'\b(?:at\s+)?(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b',
      caseSensitive: false,
    );
    for (final m in timeRx.allMatches(working)) {
      final rawH = int.parse(m.group(1)!);
      final rawMin = int.tryParse(m.group(2) ?? '0') ?? 0;
      final mer = m.group(3)?.toLowerCase();
      final hasColon = m.group(2) != null;
      if (mer == null && !hasColon) continue;
      if (rawMin < 0 || rawMin > 59) continue;
      var h = rawH;
      if (mer == 'pm' && h < 12) h += 12;
      if (mer == 'am' && h == 12) h = 0;
      if (h >= 0 && h <= 23) {
        hour = h;
        minute = rawMin;
        explicitTime = true;
        working = working.replaceFirst(m.group(0)!, '');
        break;
      }
    }

    if (!explicitTime && RegExp(r'\bnoon\b', caseSensitive: false).hasMatch(working)) {
      hour = 12;
      minute = 0;
      explicitTime = true;
      working = working.replaceFirst(RegExp(r'\bnoon\b', caseSensitive: false), '');
    }

    // Extract @Location after date/time/duration tokens are stripped so modifiers aren't swallowed.
    final atPlace = RegExp(r'@([A-Za-z0-9][A-Za-z0-9 _.-]{1,28})').firstMatch(working);
    if (atPlace != null) {
      location = atPlace.group(1)!.trim();
      working = working.replaceFirst(atPlace.group(0)!, '');
    }

    final cleanTitle = working.replaceAll(RegExp(r'\s+'), ' ').trim();
    final totalEnd = (hour * 60 + minute + durationMinutes).clamp(0, 23 * 60 + 59);

    return ParsedNaturalEntry(
      title: cleanTitle.isEmpty ? 'Quick Event' : cleanTitle,
      date: date,
      kind: kind,
      category: category,
      hour: hour,
      minute: minute,
      endHour: totalEnd ~/ 60,
      endMinute: totalEnd % 60,
      allDay: allDay,
      rrule: rrule,
      location: location,
      reminderMinutes: reminderMinutes,
    );
  }

  static CivilDate _nextOrSameWeekday(
    CivilDate anchor,
    int targetIsoDow, {
    bool forceNextWeekIfSame = false,
  }) {
    final currentDow = ChronoMath.isoWeekday(anchor);
    var delta = (targetIsoDow - currentDow + 7) % 7;
    if (delta == 0 && forceNextWeekIfSame) delta = 7;
    return ChronoMath.addCalendarDelta(anchor, CalendarDelta(days: delta));
  }
}
