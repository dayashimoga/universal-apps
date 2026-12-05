import 'chrono_ffi.dart';
import 'date_math.dart';

enum RRuleFreq { daily, weekly, monthly, yearly }

class RRuleSpec {
  const RRuleSpec({
    required this.freq,
    this.interval = 1,
    this.count,
    this.until,
    this.byDay = const [],
    this.byMonthDay = const [],
    this.byMonth = const [],
  });

  final RRuleFreq freq;
  final int interval;
  final int? count;
  final CivilDate? until;
  final List<int> byDay; // 1=Mon..7=Sun
  final List<int> byMonthDay; // 1..31
  final List<int> byMonth; // 1..12
}

class ChronoRRuleEngine {
  static int? _parseWeekdayCode(String token) {
    final clean = token.trim().replaceFirst(RegExp(r'^[+-]?\d+'), '').toUpperCase();
    return switch (clean) {
      'MO' => 1,
      'TU' => 2,
      'WE' => 3,
      'TH' => 4,
      'FR' => 5,
      'SA' => 6,
      'SU' => 7,
      _ => null,
    };
  }

  static CivilDate? parseCompactDate(String raw) {
    final datePart = raw.trim().split('T').first.replaceAll('-', '');
    if (datePart.length < 8) return null;
    final y = int.tryParse(datePart.substring(0, 4));
    final m = int.tryParse(datePart.substring(4, 6));
    final d = int.tryParse(datePart.substring(6, 8));
    if (y == null || m == null || d == null) return null;
    final cd = CivilDate(y, m, d);
    return ChronoMath.isValidGregorian(cd) ? cd : null;
  }

  static RRuleSpec? parseRRule(String rule) {
    var trimmed = rule.trim();
    if (trimmed.startsWith('RRULE:')) {
      trimmed = trimmed.substring(6);
    }
    if (trimmed.isEmpty) return null;

    RRuleFreq? freq;
    var interval = 1;
    int? count;
    CivilDate? until;
    final byDay = <int>[];
    final byMonthDay = <int>[];
    final byMonth = <int>[];

    for (final part in trimmed.split(';').where((s) => s.isNotEmpty)) {
      final eq = part.indexOf('=');
      if (eq <= 0) return null;
      final k = part.substring(0, eq).trim().toUpperCase();
      final v = part.substring(eq + 1).trim();
      switch (k) {
        case 'FREQ':
          freq = switch (v.toUpperCase()) {
            'DAILY' => RRuleFreq.daily,
            'WEEKLY' => RRuleFreq.weekly,
            'MONTHLY' => RRuleFreq.monthly,
            'YEARLY' => RRuleFreq.yearly,
            _ => null,
          };
          if (freq == null) return null;
        case 'INTERVAL':
          final parsed = int.tryParse(v);
          if (parsed == null) return null;
          interval = parsed < 1 ? 1 : parsed;
        case 'COUNT':
          final parsed = int.tryParse(v);
          if (parsed == null) return null;
          count = parsed;
        case 'UNTIL':
          until = parseCompactDate(v);
          if (until == null) return null;
        case 'BYDAY':
          for (final tok in v.split(',')) {
            final dow = _parseWeekdayCode(tok);
            if (dow != null) byDay.add(dow);
          }
        case 'BYMONTHDAY':
          for (final tok in v.split(',')) {
            final md = int.tryParse(tok);
            if (md != null && md >= 1 && md <= 31) byMonthDay.add(md);
          }
        case 'BYMONTH':
          for (final tok in v.split(',')) {
            final mo = int.tryParse(tok);
            if (mo != null && mo >= 1 && mo <= 12) byMonth.add(mo);
          }
      }
    }

    if (freq == null) return null;
    return RRuleSpec(
      freq: freq,
      interval: interval,
      count: count,
      until: until,
      byDay: byDay,
      byMonthDay: byMonthDay,
      byMonth: byMonth,
    );
  }

  static List<CivilDate> expandOccurrences({
    required CivilDate dtstart,
    String? rrule,
    List<CivilDate> exdates = const [],
    List<CivilDate> rdates = const [],
    int maxInstances = 200,
    ChronoNativeBridge? bridge,
  }) {
    final exSet = exdates.toSet();
    if (rrule == null || rrule.trim().isEmpty) {
      final out = <CivilDate>{
        if (!exSet.contains(dtstart)) dtstart,
        for (final r in rdates)
          if (!exSet.contains(r)) r,
      }.toList()
        ..sort();
      return out;
    }

    if (bridge != null && bridge.isNativeLoaded) {
      final nativeRes = bridge.dispatchOp('rrule_expand', {
        'dtstart': dtstart.toIso(),
        'rrule': rrule,
        'exdates': [for (final d in exdates) d.toIso()],
        'rdates': [for (final d in rdates) d.toIso()],
        'max_instances': maxInstances.clamp(1, 1000),
      });
      final rawList = nativeRes?['occurrences'];
      if (rawList is List) {
        final parsed = <CivilDate>[];
        for (final item in rawList) {
          if (item is Map<String, dynamic>) {
            final y = (item['year'] as num?)?.toInt();
            final m = (item['month'] as num?)?.toInt();
            final d = (item['day'] as num?)?.toInt();
            if (y != null && m != null && d != null) {
              parsed.add(CivilDate(y, m, d));
            }
          }
        }
        if (parsed.isNotEmpty || exSet.isNotEmpty) return parsed;
      }
    }

    final spec = parseRRule(rrule);
    if (spec == null) {
      return exSet.contains(dtstart) ? const [] : [dtstart];
    }

    final limit = spec.count != null && spec.count! < maxInstances ? spec.count! : maxInstances;
    final out = <CivilDate>{};
    var generated = 0;
    var stepIdx = 0;
    final startJdn = ChronoMath.toJdn(dtstart);

    while (generated < limit && stepIdx < 5000) {
      switch (spec.freq) {
        case RRuleFreq.daily:
          final d = ChronoMath.fromJdn(startJdn + stepIdx * spec.interval);
          if (spec.until != null && d.compareTo(spec.until!) > 0) {
            stepIdx = 5000;
            break;
          }
          if (_matchesFilters(d, spec)) {
            generated += 1;
            if (!exSet.contains(d)) out.add(d);
          }
        case RRuleFreq.weekly:
          final baseJdn = startJdn + stepIdx * spec.interval * 7;
          final weekMonJdn = baseJdn - (ChronoMath.isoWeekday(ChronoMath.fromJdn(baseJdn)) - 1);
          final targetDays = spec.byDay.isEmpty
              ? [ChronoMath.isoWeekday(dtstart)]
              : (List<int>.from(spec.byDay)..sort());
          for (final dow in targetDays) {
            final cand = ChronoMath.fromJdn(weekMonJdn + (dow - 1));
            if (cand.compareTo(dtstart) < 0) continue;
            if (spec.until != null && cand.compareTo(spec.until!) > 0) {
              stepIdx = 5000;
              break;
            }
            if (generated >= limit) break;
            if (spec.byMonth.isEmpty || spec.byMonth.contains(cand.month)) {
              generated += 1;
              if (!exSet.contains(cand)) out.add(cand);
            }
          }
        case RRuleFreq.monthly:
          final anchor = ChronoMath.addCalendarDelta(
            CivilDate(dtstart.year, dtstart.month, 1),
            CalendarDelta(months: stepIdx * spec.interval),
          );
          final mdays = spec.byMonthDay.isEmpty ? [dtstart.day] : spec.byMonthDay;
          final maxD = ChronoMath.daysInMonth(anchor.year, anchor.month);
          for (final md in mdays) {
            if (md <= 0 || md > maxD) continue;
            final cand = CivilDate(anchor.year, anchor.month, md);
            if (cand.compareTo(dtstart) < 0) continue;
            if (spec.until != null && cand.compareTo(spec.until!) > 0) {
              stepIdx = 5000;
              break;
            }
            if (generated >= limit) break;
            if (_matchesFilters(cand, spec)) {
              generated += 1;
              if (!exSet.contains(cand)) out.add(cand);
            }
          }
        case RRuleFreq.yearly:
          final cand = ChronoMath.addCalendarDelta(
            dtstart,
            CalendarDelta(years: stepIdx * spec.interval),
          );
          if (spec.until != null && cand.compareTo(spec.until!) > 0) {
            stepIdx = 5000;
            break;
          }
          if (_matchesFilters(cand, spec)) {
            generated += 1;
            if (!exSet.contains(cand)) out.add(cand);
          }
      }
      stepIdx += 1;
    }

    for (final r in rdates) {
      if (!exSet.contains(r)) out.add(r);
    }
    return out.toList()..sort();
  }

  static bool _matchesFilters(CivilDate d, RRuleSpec spec) {
    if (spec.byMonth.isNotEmpty && !spec.byMonth.contains(d.month)) {
      return false;
    }
    if (spec.byDay.isNotEmpty && !spec.byDay.contains(ChronoMath.isoWeekday(d))) {
      return false;
    }
    return true;
  }
}
