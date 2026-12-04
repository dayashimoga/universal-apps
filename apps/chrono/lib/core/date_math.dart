import 'dart:math' as math;

enum MonthEndPolicy { clamp, overflow, preserveEndOfMonth }

enum Feb29Policy { clampFeb28, rollMar01, strictError }

enum AltCalendarKind { gregorian, iso8601, julian, islamicTabular, hebrew, lunar }

class CivilDate implements Comparable<CivilDate> {
  const CivilDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  String toIso() {
    final neg = year < 0;
    final yStr = year.abs().toString().padLeft(4, '0');
    final mStr = month.toString().padLeft(2, '0');
    final dStr = day.toString().padLeft(2, '0');
    return '${neg ? '-' : ''}$yStr-$mStr-$dStr';
  }

  static CivilDate? tryParseIso(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final neg = s.startsWith('-');
    final body = neg ? s.substring(1) : s;
    final parts = body.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    final date = CivilDate(neg ? -y : y, m, d);
    return ChronoMath.isValidGregorian(date) ? date : null;
  }

  @override
  int compareTo(CivilDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      other is CivilDate && year == other.year && month == other.month && day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIso();
}

class CalendarDelta {
  const CalendarDelta({this.years = 0, this.months = 0, this.days = 0});

  final int years;
  final int months;
  final int days;
}

class ExactDuration {
  const ExactDuration(this.seconds);

  final int seconds;
}

class DateDiffResult {
  const DateDiffResult({
    required this.exactDays,
    required this.inclusiveDays,
    required this.years,
    required this.months,
    required this.days,
    required this.businessDays,
  });

  final int exactDays;
  final int inclusiveDays;
  final int years;
  final int months;
  final int days;
  final int businessDays;
}

class TimeZoneSlot {
  const TimeZoneSlot({
    required this.zoneId,
    required this.label,
    required this.baseOffsetMinutes,
    required this.observesUsDst,
    required this.observesEuDst,
  });

  final String zoneId;
  final String label;
  final int baseOffsetMinutes;
  final bool observesUsDst;
  final bool observesEuDst;
}

class ChronoMath {
  static const List<TimeZoneSlot> supportedZones = [
    TimeZoneSlot(zoneId: 'UTC', label: 'UTC', baseOffsetMinutes: 0, observesUsDst: false, observesEuDst: false),
    TimeZoneSlot(zoneId: 'America/New_York', label: 'New York', baseOffsetMinutes: -300, observesUsDst: true, observesEuDst: false),
    TimeZoneSlot(zoneId: 'America/Los_Angeles', label: 'Los Angeles', baseOffsetMinutes: -480, observesUsDst: true, observesEuDst: false),
    TimeZoneSlot(zoneId: 'Europe/London', label: 'London', baseOffsetMinutes: 0, observesUsDst: false, observesEuDst: true),
    TimeZoneSlot(zoneId: 'Asia/Kolkata', label: 'Kolkata', baseOffsetMinutes: 330, observesUsDst: false, observesEuDst: false),
    TimeZoneSlot(zoneId: 'Asia/Tokyo', label: 'Tokyo', baseOffsetMinutes: 540, observesUsDst: false, observesEuDst: false),
    TimeZoneSlot(zoneId: 'Australia/Sydney', label: 'Sydney', baseOffsetMinutes: 600, observesUsDst: false, observesEuDst: false),
  ];

  static bool isLeapYear(int year) {
    final m4 = (year % 4) == 0;
    final m100 = (year % 100) == 0;
    final m400 = (year % 400) == 0;
    return (m4 && !m100) || m400;
  }

  static int daysInMonth(int year, int month) {
    switch (month) {
      case 1:
      case 3:
      case 5:
      case 7:
      case 8:
      case 10:
      case 12:
        return 31;
      case 4:
      case 6:
      case 9:
      case 11:
        return 30;
      case 2:
        return isLeapYear(year) ? 29 : 28;
      default:
        throw ArgumentError('Invalid month: $month');
    }
  }

  static bool isValidGregorian(CivilDate d) {
    if (d.month < 1 || d.month > 12) return false;
    final maxD = daysInMonth(d.year, d.month);
    return d.day >= 1 && d.day <= maxD;
  }

  static int toJdn(CivilDate d) {
    final y = d.year - (d.month <= 2 ? 1 : 0);
    final era = (y >= 0 ? y : y - 399) ~/ 400;
    final yoe = y - era * 400;
    final doy = (153 * (d.month + (d.month > 2 ? -3 : 9)) + 2) ~/ 5 + d.day - 1;
    final doe = yoe * 365 + yoe ~/ 4 - yoe ~/ 100 + doy;
    return era * 146097 + doe - 719468 + 2440588;
  }

  static CivilDate fromJdn(int jdn) {
    final z = (jdn - 2440588) + 719468;
    final era = (z >= 0 ? z : z - 146096) ~/ 146097;
    final doe = z - era * 146097;
    final yoe = (doe - doe ~/ 1460 + doe ~/ 36524 - doe ~/ 146096) ~/ 365;
    final y = yoe + era * 400;
    final doy = doe - (365 * yoe + yoe ~/ 4 - yoe ~/ 100);
    final mp = (5 * doy + 2) ~/ 153;
    final d = doy - (153 * mp + 2) ~/ 5 + 1;
    final m = mp + (mp < 10 ? 3 : -9);
    return CivilDate(y + (m <= 2 ? 1 : 0), m, d);
  }

  /// ISO weekday: 1 = Monday .. 7 = Sunday
  static int isoWeekday(CivilDate d) => (toJdn(d) % 7 + 7) % 7 + 1;

  static String weekdayShort(int isoDow) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[(isoDow - 1).clamp(0, 6)];
  }

  static String monthName(int month) {
    const names = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return names[(month - 1).clamp(0, 11)];
  }

  static ({int isoYear, int isoWeek, int isoWeekday}) toIsoWeek(CivilDate d) {
    final jdn = toJdn(d);
    final dow = isoWeekday(d);
    final thu = fromJdn(jdn + (4 - dow));
    final jan4Jdn = toJdn(CivilDate(thu.year, 1, 4));
    final w1Mon = jan4Jdn - (isoWeekday(CivilDate(thu.year, 1, 4)) - 1);
    final week = (jdn - w1Mon) ~/ 7 + 1;
    return (isoYear: thu.year, isoWeek: week, isoWeekday: dow);
  }

  static CivilDate fromJdnJulian(int jdn) {
    final z = jdn - 1721118;
    final cycle = (z >= 0 ? z : z - 1460) ~/ 1461;
    final doc = z - cycle * 1461;
    final yoc = (doc - doc ~/ 1460) ~/ 365;
    final doy = doc - yoc * 365;
    final mp = (5 * doy + 2) ~/ 153;
    final d = doy - (153 * mp + 2) ~/ 5 + 1;
    final m = mp + (mp < 10 ? 3 : -9);
    return CivilDate(cycle * 4 + yoc + (m <= 2 ? 1 : 0), m, d);
  }

  static ({int year, int month, int day}) toIslamicTabular(int jdn) {
    const epoch = 1948440;
    final year = ((30 * (jdn - epoch) + 10646) ~/ 10631);
    int firstOfM(int y, int m) =>
        1 + (29.5 * (m - 1)).ceil() + (y - 1) * 354 + (3 + 11 * y) ~/ 30 + epoch - 1;
    final prior = jdn - firstOfM(year, 1);
    var m = ((prior + 0.5) / 29.5).floor() + 1;
    m = m.clamp(1, 12);
    var startM = firstOfM(year, m);
    if (startM > jdn && m > 1) {
      m -= 1;
      startM = firstOfM(year, m);
    }
    return (year: year, month: m, day: math.max(1, jdn - startM + 1));
  }

  static int _hebrewElapsedDays(int year) {
    final months = (235 * year - 234) ~/ 19;
    final parts = 12084 + 13753 * months;
    var day = months * 29 + parts ~/ 25920;
    if ((3 * (day + 1)) % 7 < 3) day += 1;
    return day;
  }

  static int _hebrewTishri1Jdn(int year) {
    final ny0 = _hebrewElapsedDays(year - 1);
    final ny1 = _hebrewElapsedDays(year);
    final ny2 = _hebrewElapsedDays(year + 1);
    var delay = 0;
    if (ny2 - ny1 == 356) {
      delay = 2;
    } else if (ny1 - ny0 == 382) {
      delay = 1;
    }
    return 347998 + ny1 + delay;
  }

  static ({int year, int month, int day}) toHebrew(int jdn) {
    const epoch = 347998;
    var year = ((jdn - epoch) / 365.2468).floor();
    while (_hebrewTishri1Jdn(year + 1) <= jdn) {
      year += 1;
    }
    final isLeap = ((7 * year + 1) % 19) < 7;
    final yd = _hebrewTishri1Jdn(year + 1) - _hebrewTishri1Jdn(year);
    final longCh = yd % 10 == 5;
    final shortKi = yd % 10 == 3;
    int mLen(int m) {
      if (m == 2 || m == 4 || m == 6 || m == 10 || m == 13) return 29;
      if (m == 12) return isLeap ? 30 : 29;
      if (m == 8) return longCh ? 30 : 29;
      if (m == 9) return shortKi ? 29 : 30;
      return 30;
    }

    var rem = jdn - _hebrewTishri1Jdn(year);
    final maxM = isLeap ? 13 : 12;
    final order = [
      for (var m = 7; m <= maxM; m++) m,
      for (var m = 1; m <= 6; m++) m,
    ];
    for (final m in order) {
      final len = mLen(m);
      if (rem < len) return (year: year, month: m, day: rem + 1);
      rem -= len;
    }
    return (year: year, month: 7, day: 1);
  }

  static ({double ageDays, double illuminationPct, String phase}) lunarInfo(int jdn) {
    const synodic = 29.530588853;
    const epoch = 2451550.2597;
    final cycle = (((jdn - epoch) / synodic) % 1.0 + 1.0) % 1.0;
    final age = cycle * synodic;
    final illum = 0.5 * (1.0 - math.cos(cycle * math.pi * 2.0)) * 100.0;
    final phase = (age < 1.8 || age > synodic - 1.8)
        ? 'New Moon'
        : age < 7.4
            ? 'First Quarter'
            : age < 14.8
                ? 'Full Moon'
                : 'Last Quarter';
    return (ageDays: age, illuminationPct: illum, phase: phase);
  }

  static String formatAltCalendar(CivilDate d, AltCalendarKind kind) {
    final jdn = toJdn(d);
    switch (kind) {
      case AltCalendarKind.gregorian:
        return d.toIso();
      case AltCalendarKind.iso8601:
        final iso = toIsoWeek(d);
        return '${iso.isoYear}-W${iso.isoWeek.toString().padLeft(2, '0')}-${iso.isoWeekday}';
      case AltCalendarKind.julian:
        return 'Jul ${fromJdnJulian(jdn).toIso()}';
      case AltCalendarKind.islamicTabular:
        final h = toIslamicTabular(jdn);
        return 'AH ${h.year}-${h.month.toString().padLeft(2, '0')}-${h.day.toString().padLeft(2, '0')}';
      case AltCalendarKind.hebrew:
        final hb = toHebrew(jdn);
        return 'AM ${hb.year}-${hb.month}-${hb.day}';
      case AltCalendarKind.lunar:
        final ln = lunarInfo(jdn);
        return '${ln.phase} (~${ln.illuminationPct.toStringAsFixed(0)}%)';
    }
  }

  static CivilDate addCalendarDelta(
    CivilDate date,
    CalendarDelta delta, {
    MonthEndPolicy mePolicy = MonthEndPolicy.clamp,
    Feb29Policy feb29Policy = Feb29Policy.clampFeb28,
  }) {
    final totalMonths = date.year * 12 + (date.month - 1) + delta.years * 12 + delta.months;
    final targetYear = totalMonths.floor() ~/ 12;
    final targetMonth = (totalMonths % 12 + 12) % 12 + 1;
    final origLast = daysInMonth(date.year, date.month);
    final targetLast = daysInMonth(targetYear, targetMonth);

    CivilDate adjusted;
    if (date.month == 2 &&
        date.day == 29 &&
        delta.years != 0 &&
        delta.months == 0 &&
        !isLeapYear(targetYear)) {
      if (feb29Policy == Feb29Policy.strictError) {
        throw StateError('Feb 29 invalid in non-leap year $targetYear');
      }
      adjusted = feb29Policy == Feb29Policy.rollMar01
          ? CivilDate(targetYear, 3, 1)
          : CivilDate(targetYear, 2, 28);
    } else if (date.day > targetLast) {
      if (mePolicy == MonthEndPolicy.overflow) {
        adjusted = fromJdn(toJdn(CivilDate(targetYear, targetMonth, targetLast)) + (date.day - targetLast));
      } else {
        adjusted = CivilDate(targetYear, targetMonth, targetLast);
      }
    } else if (mePolicy == MonthEndPolicy.preserveEndOfMonth && date.day == origLast) {
      adjusted = CivilDate(targetYear, targetMonth, targetLast);
    } else {
      adjusted = CivilDate(targetYear, targetMonth, date.day);
    }
    return delta.days != 0 ? fromJdn(toJdn(adjusted) + delta.days) : adjusted;
  }

  static DateDiffResult diffDates(
    CivilDate start,
    CivilDate end, {
    bool inclusive = false,
    Set<int> weekendDays = const {6, 7},
    Set<CivilDate> holidays = const {},
  }) {
    final j1 = toJdn(start);
    final j2 = toJdn(end);
    final exact = j2 - j1;
    final sign = exact < 0 ? -1 : 1;
    final a = exact >= 0 ? start : end;
    final b = exact >= 0 ? end : start;

    var y = b.year - a.year;
    var m = b.month - a.month;
    var d = b.day - a.day;
    if (d < 0) {
      m -= 1;
      final pm = b.month == 1 ? 12 : b.month - 1;
      final py = b.month == 1 ? b.year - 1 : b.year;
      d += daysInMonth(py, pm);
    }
    if (m < 0) {
      y -= 1;
      m += 12;
    }

    final lo = math.min(j1, j2);
    final hi = inclusive ? math.max(j1, j2) : math.max(j1, j2) - 1;
    var bdays = 0;
    for (var j = lo; j <= hi; j++) {
      final dt = fromJdn(j);
      if (!weekendDays.contains(isoWeekday(dt)) && !holidays.contains(dt)) {
        bdays += 1;
      }
    }
    return DateDiffResult(
      exactDays: exact,
      inclusiveDays: inclusive ? (exact >= 0 ? exact + 1 : exact - 1) : exact,
      years: y * sign,
      months: m * sign,
      days: d * sign,
      businessDays: bdays * sign,
    );
  }

  static List<CivilDate> findFridayThe13ths(int startYear, int endYear) {
    final out = <CivilDate>[];
    for (var y = startYear; y <= endYear; y++) {
      for (var m = 1; m <= 12; m++) {
        final d = CivilDate(y, m, 13);
        if (isoWeekday(d) == 5) out.add(d);
      }
    }
    return out;
  }

  static List<int> findMatchingYears(int refYear, int startYear, int endYear) {
    final refDow = isoWeekday(CivilDate(refYear, 1, 1));
    final refLeap = isLeapYear(refYear);
    return [
      for (var y = startYear; y <= endYear; y++)
        if (y != refYear && isoWeekday(CivilDate(y, 1, 1)) == refDow && isLeapYear(y) == refLeap) y,
    ];
  }

  static List<int> weekdayDistribution(CivilDate start, CivilDate end) {
    final j1 = math.min(toJdn(start), toJdn(end));
    final j2 = math.max(toJdn(start), toJdn(end));
    final total = j2 - j1 + 1;
    final fullWeeks = total ~/ 7;
    final rem = total % 7;
    final counts = List<int>.filled(7, fullWeeks);
    final startIdx = isoWeekday(fromJdn(j1)) - 1;
    for (var i = 0; i < rem; i++) {
      counts[(startIdx + i) % 7] += 1;
    }
    return counts;
  }

  static int zoneOffsetMinutesForDate(TimeZoneSlot slot, CivilDate d) {
    var extra = 0;
    if (slot.observesUsDst) {
      // US DST: 2nd Sun Mar .. 1st Sun Nov
      final mar1Dow = isoWeekday(CivilDate(d.year, 3, 1));
      final mar2Sun = 1 + ((7 - mar1Dow) % 7) + 7;
      final nov1Dow = isoWeekday(CivilDate(d.year, 11, 1));
      final nov1Sun = 1 + ((7 - nov1Dow) % 7);
      if (d.compareTo(CivilDate(d.year, 3, mar2Sun)) >= 0 &&
          d.compareTo(CivilDate(d.year, 11, nov1Sun)) < 0) {
        extra = 60;
      }
    } else if (slot.observesEuDst) {
      // EU DST: Last Sun Mar .. Last Sun Oct
      final mar31Dow = isoWeekday(CivilDate(d.year, 3, 31));
      final marLastSun = 31 - (mar31Dow % 7);
      final oct31Dow = isoWeekday(CivilDate(d.year, 10, 31));
      final octLastSun = 31 - (oct31Dow % 7);
      if (d.compareTo(CivilDate(d.year, 3, marLastSun)) >= 0 &&
          d.compareTo(CivilDate(d.year, 10, octLastSun)) < 0) {
        extra = 60;
      }
    }
    return slot.baseOffsetMinutes + extra;
  }
}
