import '../core/date_math.dart';
import '../data/chrono_repository.dart';

class ReminderNotification {
  const ReminderNotification({
    required this.key,
    required this.entryId,
    required this.title,
    required this.occurrenceDate,
    required this.eventHour,
    required this.eventMinute,
    required this.minutesBefore,
    required this.category,
    this.location = '',
  });

  final String key;
  final String entryId;
  final String title;
  final CivilDate occurrenceDate;
  final int eventHour;
  final int eventMinute;
  final int minutesBefore;
  final String category;
  final String location;

  String get formattedEventTime =>
      '${eventHour.toString().padLeft(2, '0')}:${eventMinute.toString().padLeft(2, '0')}';
}

class ChronoReminderEngine {
  static List<ReminderNotification> evaluateDueReminders({
    required ChronoRepository repo,
    required DateTime now,
    Set<String> dismissedKeys = const {},
    Duration upcomingWindow = const Duration(hours: 24),
  }) {
    final anchorToday = CivilDate(now.year, now.month, now.day);
    final yesterday = ChronoMath.addCalendarDelta(anchorToday, const CalendarDelta(days: -1));
    final tomorrow = ChronoMath.addCalendarDelta(anchorToday, const CalendarDelta(days: 1));
    final dates = [yesterday, anchorToday, tomorrow];
    final seenKeys = <String>{};
    final out = <ReminderNotification>[];

    for (final e in repo.allEntries) {
      if (e.completed || e.isVirtualHoliday || e.reminderMinutes == null) continue;
      final occs = repo.expandEntryOccurrences(e);
      for (final d in dates) {
        if (!occs.contains(d)) continue;
        final eventStart = DateTime(
          d.year,
          d.month,
          d.day,
          e.allDay ? 9 : e.hour,
          e.allDay ? 0 : e.minute,
        );
        final triggerAt = eventStart.subtract(Duration(minutes: e.reminderMinutes!));
        final cutoffEnd = now.add(upcomingWindow);
        final graceStart = now.subtract(const Duration(minutes: 60));

        if (!triggerAt.isAfter(cutoffEnd) && !eventStart.isBefore(graceStart)) {
          final key = '${e.id}@${d.toIso()}@${e.reminderMinutes}';
          if (dismissedKeys.contains(key) || !seenKeys.add(key)) continue;
          out.add(ReminderNotification(
            key: key,
            entryId: e.id,
            title: e.title,
            occurrenceDate: d,
            eventHour: e.allDay ? 9 : e.hour,
            eventMinute: e.allDay ? 0 : e.minute,
            minutesBefore: e.reminderMinutes!,
            category: e.category,
            location: e.location,
          ));
        }
      }
    }

    out.sort((a, b) {
      final dc = a.occurrenceDate.compareTo(b.occurrenceDate);
      if (dc != 0) return dc;
      final tc = (a.eventHour * 60 + a.eventMinute).compareTo(b.eventHour * 60 + b.eventMinute);
      return tc != 0 ? tc : a.title.compareTo(b.title);
    });
    return out;
  }
}
