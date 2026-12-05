import 'date_math.dart';

class HolidayPackInfo {
  const HolidayPackInfo({
    required this.id,
    required this.label,
    required this.regionName,
  });

  final String id;
  final String label;
  final String regionName;
}

class ResolvedHoliday {
  const ResolvedHoliday({
    required this.packId,
    required this.name,
    required this.date,
  });

  final String packId;
  final String name;
  final CivilDate date;
}

class ChronoHolidayPacks {
  static const List<HolidayPackInfo> catalog = [
    HolidayPackInfo(id: 'US', label: 'US', regionName: 'United States Federal'),
    HolidayPackInfo(id: 'IN', label: 'India', regionName: 'India National'),
    HolidayPackInfo(id: 'UK', label: 'UK', regionName: 'United Kingdom Bank'),
    HolidayPackInfo(id: 'EU', label: 'EU', regionName: 'European Union Core'),
    HolidayPackInfo(id: 'JP', label: 'Japan', regionName: 'Japan National'),
    HolidayPackInfo(id: 'ISO', label: 'ISO', regionName: 'ISO & Astronomical'),
  ];

  static CivilDate _observedWeekend(CivilDate d) {
    final dow = ChronoMath.isoWeekday(d);
    if (dow == 6) return ChronoMath.addCalendarDelta(d, const CalendarDelta(days: -1));
    if (dow == 7) return ChronoMath.addCalendarDelta(d, const CalendarDelta(days: 1));
    return d;
  }

  static CivilDate _monSubWeekend(CivilDate d) {
    final dow = ChronoMath.isoWeekday(d);
    if (dow == 6) return ChronoMath.addCalendarDelta(d, const CalendarDelta(days: 2));
    if (dow == 7) return ChronoMath.addCalendarDelta(d, const CalendarDelta(days: 1));
    return d;
  }

  static CivilDate _nthWeekday(int year, int month, int weekdayIso, int nth) {
    if (nth > 0) {
      final firstDow = ChronoMath.isoWeekday(CivilDate(year, month, 1));
      final offset = (weekdayIso - firstDow + 7) % 7;
      final day = 1 + offset + (nth - 1) * 7;
      return CivilDate(year, month, day);
    }
    final maxD = ChronoMath.daysInMonth(year, month);
    final lastDow = ChronoMath.isoWeekday(CivilDate(year, month, maxD));
    final offset = (lastDow - weekdayIso + 7) % 7;
    final day = maxD - offset;
    return CivilDate(year, month, day);
  }

  static List<ResolvedHoliday> holidaysForPackYear(String packId, int year) {
    switch (packId.toUpperCase()) {
      case 'US':
        return [
          ResolvedHoliday(packId: 'US', name: "New Year's Day", date: _observedWeekend(CivilDate(year, 1, 1))),
          ResolvedHoliday(packId: 'US', name: 'MLK Jr. Day', date: _nthWeekday(year, 1, 1, 3)),
          ResolvedHoliday(packId: 'US', name: "Presidents' Day", date: _nthWeekday(year, 2, 1, 3)),
          ResolvedHoliday(packId: 'US', name: 'Memorial Day', date: _nthWeekday(year, 5, 1, -1)),
          ResolvedHoliday(packId: 'US', name: 'Juneteenth', date: _observedWeekend(CivilDate(year, 6, 19))),
          ResolvedHoliday(packId: 'US', name: 'Independence Day', date: _observedWeekend(CivilDate(year, 7, 4))),
          ResolvedHoliday(packId: 'US', name: 'Labor Day', date: _nthWeekday(year, 9, 1, 1)),
          ResolvedHoliday(packId: 'US', name: 'Veterans Day', date: _observedWeekend(CivilDate(year, 11, 11))),
          ResolvedHoliday(packId: 'US', name: 'Thanksgiving Day', date: _nthWeekday(year, 11, 4, 4)),
          ResolvedHoliday(packId: 'US', name: 'Christmas Day', date: _observedWeekend(CivilDate(year, 12, 25))),
        ];
      case 'IN':
        return [
          ResolvedHoliday(packId: 'IN', name: 'Republic Day', date: CivilDate(year, 1, 26)),
          ResolvedHoliday(packId: 'IN', name: 'Ambedkar Jayanti', date: CivilDate(year, 4, 14)),
          ResolvedHoliday(packId: 'IN', name: 'May Day', date: CivilDate(year, 5, 1)),
          ResolvedHoliday(packId: 'IN', name: 'Independence Day', date: CivilDate(year, 8, 15)),
          ResolvedHoliday(packId: 'IN', name: 'Gandhi Jayanti', date: CivilDate(year, 10, 2)),
          ResolvedHoliday(packId: 'IN', name: 'Christmas Day', date: CivilDate(year, 12, 25)),
        ];
      case 'UK':
        return [
          ResolvedHoliday(packId: 'UK', name: "New Year's Day", date: _monSubWeekend(CivilDate(year, 1, 1))),
          ResolvedHoliday(packId: 'UK', name: 'Early May Bank Holiday', date: _nthWeekday(year, 5, 1, 1)),
          ResolvedHoliday(packId: 'UK', name: 'Spring Bank Holiday', date: _nthWeekday(year, 5, 1, -1)),
          ResolvedHoliday(packId: 'UK', name: 'Summer Bank Holiday', date: _nthWeekday(year, 8, 1, -1)),
          ResolvedHoliday(packId: 'UK', name: 'Christmas Day', date: _monSubWeekend(CivilDate(year, 12, 25))),
          ResolvedHoliday(packId: 'UK', name: 'Boxing Day', date: _monSubWeekend(CivilDate(year, 12, 26))),
        ];
      case 'EU':
        return [
          ResolvedHoliday(packId: 'EU', name: "New Year's Day", date: CivilDate(year, 1, 1)),
          ResolvedHoliday(packId: 'EU', name: 'Labour Day', date: CivilDate(year, 5, 1)),
          ResolvedHoliday(packId: 'EU', name: 'Europe Day', date: CivilDate(year, 5, 9)),
          ResolvedHoliday(packId: 'EU', name: 'Assumption Day', date: CivilDate(year, 8, 15)),
          ResolvedHoliday(packId: 'EU', name: 'All Saints Day', date: CivilDate(year, 11, 1)),
          ResolvedHoliday(packId: 'EU', name: 'Christmas Day', date: CivilDate(year, 12, 25)),
          ResolvedHoliday(packId: 'EU', name: "St. Stephen's Day", date: CivilDate(year, 12, 26)),
        ];
      case 'JP':
        return [
          ResolvedHoliday(packId: 'JP', name: 'Shōgatsu (New Year)', date: CivilDate(year, 1, 1)),
          ResolvedHoliday(packId: 'JP', name: 'Coming of Age Day', date: _nthWeekday(year, 1, 1, 2)),
          ResolvedHoliday(packId: 'JP', name: 'National Foundation Day', date: _monSubWeekend(CivilDate(year, 2, 11))),
          ResolvedHoliday(packId: 'JP', name: "Emperor's Birthday", date: _monSubWeekend(CivilDate(year, 2, 23))),
          ResolvedHoliday(packId: 'JP', name: 'Shōwa Day', date: _monSubWeekend(CivilDate(year, 4, 29))),
          ResolvedHoliday(packId: 'JP', name: 'Constitution Memorial', date: CivilDate(year, 5, 3)),
          ResolvedHoliday(packId: 'JP', name: 'Greenery Day', date: CivilDate(year, 5, 4)),
          ResolvedHoliday(packId: 'JP', name: "Children's Day", date: _monSubWeekend(CivilDate(year, 5, 5))),
          ResolvedHoliday(packId: 'JP', name: 'Marine Day', date: _nthWeekday(year, 7, 1, 3)),
          ResolvedHoliday(packId: 'JP', name: 'Mountain Day', date: _monSubWeekend(CivilDate(year, 8, 11))),
          ResolvedHoliday(packId: 'JP', name: 'Respect for the Aged Day', date: _nthWeekday(year, 9, 1, 3)),
          ResolvedHoliday(packId: 'JP', name: 'Sports Day', date: _nthWeekday(year, 10, 1, 2)),
          ResolvedHoliday(packId: 'JP', name: 'Culture Day', date: _monSubWeekend(CivilDate(year, 11, 3))),
          ResolvedHoliday(packId: 'JP', name: 'Labor Thanksgiving Day', date: _monSubWeekend(CivilDate(year, 11, 23))),
        ];
      case 'ISO':
        return [
          ResolvedHoliday(packId: 'ISO', name: 'Q1 Start', date: CivilDate(year, 1, 1)),
          if (ChronoMath.isLeapYear(year))
            ResolvedHoliday(packId: 'ISO', name: 'Leap Day Anchor', date: CivilDate(year, 2, 29)),
          ResolvedHoliday(packId: 'ISO', name: 'Vernal Equinox Anchor', date: CivilDate(year, 3, 20)),
          ResolvedHoliday(packId: 'ISO', name: 'Q2 Start', date: CivilDate(year, 4, 1)),
          ResolvedHoliday(packId: 'ISO', name: 'Summer Solstice Anchor', date: CivilDate(year, 6, 21)),
          ResolvedHoliday(packId: 'ISO', name: 'Q3 Start', date: CivilDate(year, 7, 1)),
          ResolvedHoliday(packId: 'ISO', name: 'Autumnal Equinox Anchor', date: CivilDate(year, 9, 22)),
          ResolvedHoliday(packId: 'ISO', name: 'Q4 Start', date: CivilDate(year, 10, 1)),
          ResolvedHoliday(packId: 'ISO', name: 'Winter Solstice Anchor', date: CivilDate(year, 12, 21)),
        ];
      default:
        return const [];
    }
  }

  static List<ResolvedHoliday> holidaysForDate(CivilDate date, Set<String> enabledPacks) {
    if (enabledPacks.isEmpty) return const [];
    final out = <ResolvedHoliday>[];
    for (final pack in enabledPacks) {
      for (final h in holidaysForPackYear(pack, date.year)) {
        if (h.date == date) out.add(h);
      }
    }
    return out;
  }

  static Set<CivilDate> holidayDateSetForYears(
    int startYear,
    int endYear,
    Set<String> enabledPacks,
  ) {
    final out = <CivilDate>{};
    for (var y = startYear; y <= endYear; y++) {
      for (final pack in enabledPacks) {
        for (final h in holidaysForPackYear(pack, y)) {
          out.add(h.date);
        }
      }
    }
    return out;
  }
}
