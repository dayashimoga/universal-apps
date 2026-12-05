use chrono_core::arithmetic::{
    add_calendar_delta, add_exact_duration, diff_calendar_dates, fiscal_and_academic_info,
    is_gregorian_leap_year,
};
use chrono_core::calendars::{
    gregorian_to_iso_week, gregorian_to_jdn, hebrew_to_jdn, historical_to_jdn,
    islamic_tabular_to_jdn, jdn_to_gregorian, jdn_to_hebrew, jdn_to_islamic_tabular,
    jdn_to_julian, julian_to_jdn, lunar_info_from_jdn,
};
use chrono_core::ics::{parse_ics, serialize_ics, IcsEvent};
use chrono_core::patterns::{
    find_friday_the_13ths, find_matching_calendar_years, find_nth_weekday_in_month,
    verified_historical_milestones, weekday_distribution,
};
use chrono_core::rrule::expand_rrule;
use chrono_core::store::{ChronoRecord, ChronoStore};
use chrono_core::types::{
    CalendarDelta, CivilDate, DstFoldPolicy, DstGapPolicy, ExactDuration, Feb29Policy,
    MonthEndPolicy,
};
use chrono_core::tz::{
    add_calendar_days_vs_elapsed_seconds, convert_epoch_across_zones, resolve_local_datetime,
};
use chrono_core::workdays::{add_business_days, count_business_days, HolidayRule, WeekendConfig};
use chrono_core::{chrono_dispatch_json, chrono_free_string, dispatch_json_command};
use std::ffi::{CStr, CString};

#[test]
fn reference_gregorian_leap_iso_and_month_end_policies() {
    assert!(!is_gregorian_leap_year(1900));
    assert!(is_gregorian_leap_year(2000));
    assert!(is_gregorian_leap_year(2024));
    assert!(!is_gregorian_leap_year(2100));
    assert!(is_gregorian_leap_year(-400));

    // ISO-8601 published edge vectors
    assert_eq!(gregorian_to_iso_week(CivilDate::new(2020, 12, 31)).unwrap(), (2020, 53, 4));
    assert_eq!(gregorian_to_iso_week(CivilDate::new(2021, 1, 1)).unwrap(), (2020, 53, 5));
    assert_eq!(gregorian_to_iso_week(CivilDate::new(2025, 12, 29)).unwrap(), (2026, 1, 1));
    assert_eq!(gregorian_to_iso_week(CivilDate::new(2019, 12, 30)).unwrap(), (2020, 1, 1));

    // Month-end & Feb 29 policies
    let jan31 = CivilDate::new(2023, 1, 31);
    assert_eq!(
        add_calendar_delta(jan31, CalendarDelta { years: 0, months: 1, days: 0 }, MonthEndPolicy::Clamp, Feb29Policy::ClampFeb28).unwrap(),
        CivilDate::new(2023, 2, 28)
    );
    assert_eq!(
        add_calendar_delta(jan31, CalendarDelta { years: 0, months: 1, days: 0 }, MonthEndPolicy::Overflow, Feb29Policy::ClampFeb28).unwrap(),
        CivilDate::new(2023, 3, 3)
    );
    let apr30 = CivilDate::new(2023, 4, 30);
    assert_eq!(
        add_calendar_delta(apr30, CalendarDelta { years: 0, months: 1, days: 0 }, MonthEndPolicy::PreserveEndOfMonth, Feb29Policy::ClampFeb28).unwrap(),
        CivilDate::new(2023, 5, 31)
    );
    let leap = CivilDate::new(2024, 2, 29);
    assert_eq!(
        add_calendar_delta(leap, CalendarDelta { years: 1, months: 0, days: 0 }, MonthEndPolicy::Clamp, Feb29Policy::RollMar01).unwrap(),
        CivilDate::new(2025, 3, 1)
    );
    assert!(
        add_calendar_delta(leap, CalendarDelta { years: 1, months: 0, days: 0 }, MonthEndPolicy::Clamp, Feb29Policy::StrictError).is_err()
    );

    let diff = diff_calendar_dates(CivilDate::new(2024, 1, 15), CivilDate::new(2024, 3, 20), true).unwrap();
    assert_eq!(diff.exact_days, 65);
    assert_eq!(diff.inclusive_days, 66);
    assert_eq!(diff.months, 2);
    assert_eq!(diff.days, 5);

    let fiscal = fiscal_and_academic_info(CivilDate::new(2026, 11, 15), 10, 9).unwrap();
    assert_eq!(fiscal.fiscal_year, 2027);
    assert_eq!(fiscal.fiscal_quarter, 1);
    assert_eq!(fiscal.academic_year_label, "2026-2027");
}

#[test]
fn reference_multicalendar_julian_hijri_hebrew_and_lunar() {
    // Oct 4, 1582 Julian -> Oct 15, 1582 Gregorian consecutive JDN
    let j_jul = historical_to_jdn(CivilDate::new(1582, 10, 4)).unwrap();
    let j_greg = historical_to_jdn(CivilDate::new(1582, 10, 15)).unwrap();
    assert_eq!(j_greg - j_jul, 1);
    assert!(historical_to_jdn(CivilDate::new(1582, 10, 10)).is_err());
    assert_eq!(jdn_to_julian(julian_to_jdn(CivilDate::new(1582, 10, 4)).unwrap()), CivilDate::new(1582, 10, 4));

    // Extreme proleptic roundtrips
    for d in [
        CivilDate::new(-3000, 3, 15),
        CivilDate::new(0, 2, 29),
        CivilDate::new(1970, 1, 1),
        CivilDate::new(2026, 12, 4),
        CivilDate::new(9999, 12, 31),
    ] {
        let j = gregorian_to_jdn(d).unwrap();
        assert_eq!(jdn_to_gregorian(j).unwrap(), d);
    }

    // Islamic Tabular Civil (Reingold epoch JDN 1948440) reference vectors:
    // 1990-07-24 == 1411-01-01 AH; 2024-07-08 == 1446-01-01 AH
    let j_1990 = gregorian_to_jdn(CivilDate::new(1990, 7, 24)).unwrap();
    assert_eq!(jdn_to_islamic_tabular(j_1990), (1411, 1, 1));
    assert_eq!(islamic_tabular_to_jdn(1411, 1, 1).unwrap(), j_1990);
    let j_hijri = gregorian_to_jdn(CivilDate::new(2024, 7, 8)).unwrap();
    assert_eq!(jdn_to_islamic_tabular(j_hijri), (1446, 1, 1));
    assert_eq!(islamic_tabular_to_jdn(1446, 1, 1).unwrap(), j_hijri);

    // Hebrew Rosh Hashanah reference vectors (Tishri 1 = month 7)
    let j_rh5785 = gregorian_to_jdn(CivilDate::new(2024, 10, 3)).unwrap();
    assert_eq!(jdn_to_hebrew(j_rh5785), (5785, 7, 1));
    assert_eq!(hebrew_to_jdn(5785, 7, 1).unwrap(), j_rh5785);

    let j_rh5761 = gregorian_to_jdn(CivilDate::new(2000, 9, 30)).unwrap();
    assert_eq!(jdn_to_hebrew(j_rh5761), (5761, 7, 1));
    let j_rh5786 = gregorian_to_jdn(CivilDate::new(2025, 9, 23)).unwrap();
    assert_eq!(jdn_to_hebrew(j_rh5786), (5786, 7, 1));

    let moon = lunar_info_from_jdn(gregorian_to_jdn(CivilDate::new(2000, 1, 6)).unwrap());
    assert!(moon.is_approximate);
    assert!(moon.illumination_pct < 5.0);
    let mut phases = std::collections::HashSet::new();
    let j_new = gregorian_to_jdn(CivilDate::new(2000, 1, 6)).unwrap();
    for off in 0..30 {
        phases.insert(lunar_info_from_jdn(j_new + off).phase_name);
    }
    assert!(phases.len() >= 7);
}

#[test]
fn reference_iana_dst_calendar_vs_elapsed_separation() {
    // US Spring-forward gap: 2024-03-10 02:30 America/New_York
    assert!(resolve_local_datetime(
        "America/New_York",
        CivilDate::new(2024, 3, 10),
        2,
        30,
        0,
        DstGapPolicy::StrictError,
        DstFoldPolicy::Earlier
    )
    .is_err());
    let shifted = resolve_local_datetime(
        "America/New_York",
        CivilDate::new(2024, 3, 10),
        2,
        30,
        0,
        DstGapPolicy::ShiftForward,
        DstFoldPolicy::Earlier,
    )
    .unwrap();
    assert_eq!(shifted.status, "gap_shifted");

    // US Fall-back fold: 2024-11-03 01:30 America/New_York (-4h EDT vs -5h EST)
    let early = resolve_local_datetime(
        "America/New_York",
        CivilDate::new(2024, 11, 3),
        1,
        30,
        0,
        DstGapPolicy::ShiftForward,
        DstFoldPolicy::Earlier,
    )
    .unwrap();
    let late = resolve_local_datetime(
        "America/New_York",
        CivilDate::new(2024, 11, 3),
        1,
        30,
        0,
        DstGapPolicy::ShiftForward,
        DstFoldPolicy::Later,
    )
    .unwrap();
    assert_eq!(early.utc_offset_seconds, -14400);
    assert_eq!(late.utc_offset_seconds, -18000);
    assert_eq!(late.utc_epoch_seconds - early.utc_epoch_seconds, 3600);

    // Calendar 1 day vs Exact 86,400 seconds across Spring Forward
    let cmp = add_calendar_days_vs_elapsed_seconds(
        "America/New_York",
        CivilDate::new(2024, 3, 9),
        12,
        0,
        0,
        1,
    )
    .unwrap();
    assert_eq!(cmp.difference_seconds, 3600);
    assert_eq!(add_exact_duration(1000, ExactDuration { seconds: 500 }), 1500);

    let multi = convert_epoch_across_zones(early.utc_epoch_seconds, &["UTC".into(), "Asia/Tokyo".into()]).unwrap();
    assert_eq!(multi[0].utc_offset_seconds, 0);
    assert_eq!(multi[1].utc_offset_seconds, 32400);

    // Extra tz.rs branch & error coverage (jiff parity)
    let gap_back = resolve_local_datetime(
        "America/New_York",
        CivilDate::new(2024, 3, 10),
        2,
        30,
        0,
        DstGapPolicy::ShiftBackward,
        DstFoldPolicy::Earlier,
    )
    .unwrap();
    assert_eq!(gap_back.status, "gap_shifted");
    assert_eq!(gap_back.utc_offset_seconds, -18000);
    assert!(resolve_local_datetime(
        "America/New_York",
        CivilDate::new(2024, 11, 3),
        1,
        30,
        0,
        DstGapPolicy::ShiftForward,
        DstFoldPolicy::StrictError,
    )
    .is_err());
    assert!(resolve_local_datetime(
        "Mars/Olympus_Mons",
        CivilDate::new(2024, 1, 1),
        12,
        0,
        0,
        DstGapPolicy::ShiftForward,
        DstFoldPolicy::Earlier,
    )
    .is_err());
    assert!(resolve_local_datetime(
        "UTC",
        CivilDate::new(2024, 13, 1),
        12,
        0,
        0,
        DstGapPolicy::ShiftForward,
        DstFoldPolicy::Earlier,
    )
    .is_err());
    assert!(resolve_local_datetime(
        "UTC",
        CivilDate::new(2024, 1, 1),
        25,
        0,
        0,
        DstGapPolicy::ShiftForward,
        DstFoldPolicy::Earlier,
    )
    .is_err());
}

#[test]
fn reference_workdays_patterns_rrule_ics_and_ffi() {
    let holidays = vec![
        HolidayRule::NthWeekday {
            name: "Thanksgiving".into(),
            month: 11,
            weekday_iso: 4,
            nth: 4,
        },
        HolidayRule::FixedDate {
            name: "New Year".into(),
            month: 1,
            day: 1,
            observed_shift: true,
        },
    ];
    let bdays = count_business_days(
        CivilDate::new(2024, 11, 25),
        CivilDate::new(2024, 11, 29),
        true,
        &WeekendConfig::default(),
        &holidays,
    )
    .unwrap();
    assert_eq!(bdays, 4); // Mon, Tue, Wed, Fri (Thu is Thanksgiving 2024-11-28)
    assert_eq!(
        add_business_days(CivilDate::new(2024, 11, 27), 1, &WeekendConfig::default(), &holidays).unwrap(),
        CivilDate::new(2024, 11, 29)
    );

    assert_eq!(
        find_friday_the_13ths(2026, 2026).unwrap(),
        vec![
            CivilDate::new(2026, 2, 13),
            CivilDate::new(2026, 3, 13),
            CivilDate::new(2026, 11, 13)
        ]
    );
    assert_eq!(find_nth_weekday_in_month(2024, 5, 1, -1).unwrap(), CivilDate::new(2024, 5, 27));
    let matching = find_matching_calendar_years(2024, 1990, 2060).unwrap();
    assert!(matching.contains(&1996) && matching.contains(&2052));
    assert_eq!(weekday_distribution(CivilDate::new(2024, 1, 1), CivilDate::new(2024, 1, 7)).unwrap(), [1, 1, 1, 1, 1, 1, 1]);
    assert!(verified_historical_milestones().len() >= 5);

    // RRULE + EXDATE + RDATE
    let occ = expand_rrule(
        CivilDate::new(2026, 1, 5),
        "FREQ=WEEKLY;BYDAY=MO,WE;COUNT=4",
        &[CivilDate::new(2026, 1, 7)],
        &[CivilDate::new(2026, 1, 20)],
        20,
    )
    .unwrap();
    assert_eq!(
        occ,
        vec![
            CivilDate::new(2026, 1, 5),
            CivilDate::new(2026, 1, 12),
            CivilDate::new(2026, 1, 14),
            CivilDate::new(2026, 1, 20),
        ]
    );

    // ICS serialize -> parse roundtrip (with line folding & escaped commas)
    let ev = IcsEvent {
        uid: "chrono-ref-1".into(),
        summary: "Quarterly Planning, Team A; Sync".into(),
        dtstart: CivilDate::new(2026, 3, 1),
        dtend: Some(CivilDate::new(2026, 3, 2)),
        tzid: Some("America/New_York".into()),
        rrule: Some("FREQ=MONTHLY;COUNT=3".into()),
        exdates: vec![CivilDate::new(2026, 4, 1)],
        description: Some("Line 1\nLine 2".into()),
    };
    let serialized = serialize_ics(std::slice::from_ref(&ev));
    let parsed = parse_ics(&serialized).unwrap();
    assert_eq!(parsed, vec![ev]);

    // Dispatcher + C-ABI roundtrip
    let rpc = dispatch_json_command(r#"{"op":"convert_calendars","params":{"date":"2024-07-08"}}"#);
    assert!(rpc.contains(r#""ok":true"#));
    assert!(rpc.contains(r#""year":1446"#));

    let c_req = CString::new(r#"{"op":"leap_check","params":{"year":2000}}"#).unwrap();
    unsafe {
        let out_ptr = chrono_dispatch_json(c_req.as_ptr());
        assert!(!out_ptr.is_null());
        let reply = CStr::from_ptr(out_ptr).to_string_lossy().into_owned();
        chrono_free_string(out_ptr);
        assert!(reply.contains(r#""is_leap":true"#));
        assert!(chrono_dispatch_json(std::ptr::null()).is_null());
        chrono_free_string(std::ptr::null_mut());
    }
}

#[test]
fn reference_rrule_all_frequencies_workday_edges_and_dispatcher_ops() {
    // DAILY with INTERVAL & UNTIL
    let daily = expand_rrule(
        CivilDate::new(2026, 2, 1),
        "RRULE:FREQ=DAILY;INTERVAL=2;UNTIL=20260206",
        &[],
        &[],
        20,
    )
    .unwrap();
    assert_eq!(
        daily,
        vec![
            CivilDate::new(2026, 2, 1),
            CivilDate::new(2026, 2, 3),
            CivilDate::new(2026, 2, 5),
        ]
    );

    // MONTHLY with BYMONTHDAY & Feb clamping skip
    let monthly = expand_rrule(
        CivilDate::new(2026, 1, 31),
        "FREQ=MONTHLY;BYMONTHDAY=31;COUNT=3",
        &[],
        &[],
        10,
    )
    .unwrap();
    assert_eq!(
        monthly,
        vec![
            CivilDate::new(2026, 1, 31),
            CivilDate::new(2026, 3, 31),
            CivilDate::new(2026, 5, 31),
        ]
    );

    // YEARLY with Feb 29 clamping & error invalid FREQ
    let yearly = expand_rrule(
        CivilDate::new(2024, 2, 29),
        "FREQ=YEARLY;INTERVAL=1;UNTIL=20270301",
        &[],
        &[],
        10,
    )
    .unwrap();
    assert_eq!(yearly.len(), 4);
    assert!(expand_rrule(CivilDate::new(2026, 1, 1), "FREQ=HOURLY", &[], &[], 5).is_err());
    assert!(expand_rrule(CivilDate::new(2026, 1, 1), "INVALID", &[], &[], 5).is_err());

    // Workday backward, ExactDate holiday, MENA Fri/Sat weekend & all-weekend error
    let mena = WeekendConfig {
        weekend_iso_days: vec![5, 6],
        first_day_of_week: 7,
    };
    let rules = vec![
        HolidayRule::ExactDate {
            name: "Founder Day".into(),
            date: CivilDate::new(2026, 12, 3),
        },
        HolidayRule::NthWeekday {
            name: "Last Fri Nov".into(),
            month: 11,
            weekday_iso: 5,
            nth: -1,
        },
    ];
    let back_bd = add_business_days(CivilDate::new(2026, 12, 6), -1, &mena, &rules).unwrap();
    assert_eq!(back_bd, CivilDate::new(2026, 12, 2)); // Dec 5=Sat(wknd), Dec 4=Fri(wknd), Dec 3=holiday
    assert_eq!(
        add_business_days(CivilDate::new(2026, 12, 6), 0, &mena, &rules).unwrap(),
        CivilDate::new(2026, 12, 6)
    );
    let rev_cnt = count_business_days(
        CivilDate::new(2026, 12, 6),
        CivilDate::new(2026, 12, 1),
        false,
        &mena,
        &rules,
    )
    .unwrap();
    assert!(rev_cnt < 0);
    let all_wknd = WeekendConfig {
        weekend_iso_days: vec![1, 2, 3, 4, 5, 6, 7],
        first_day_of_week: 1,
    };
    assert!(add_business_days(CivilDate::new(2026, 12, 1), 1, &all_wknd, &[]).is_err());

    // Exercise all remaining JSON command dispatcher ops + error paths
    for payload in [
        r#"{"op":"calendar_add","params":{"date":"2024-01-31","months":1}}"#,
        r#"{"op":"date_diff","params":{"start":"2026-01-01","end":"2026-01-10","inclusive":true}}"#,
        r#"{"op":"calendar_vs_elapsed","params":{"tz":"America/New_York","date":"2024-03-09","hour":12,"days":1}}"#,
        r#"{"op":"patterns_friday13","params":{"start_year":2026,"end_year":2026}}"#,
        r#"{"op":"rrule_expand","params":{"dtstart":"2026-01-01","rrule":"FREQ=DAILY;COUNT=2"}}"#,
        r#"{"op":"ics_serialize","params":{"events":[{"uid":"u1","summary":"Demo","dtstart":{"year":2026,"month":5,"day":1},"dtend":null,"tzid":null,"rrule":null,"exdates":[],"description":null}]}}"#,
        r#"{"op":"ics_parse","params":{"ics":"BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:u1\r\nSUMMARY:Hello\\, World\r\nDTSTART:20260501\r\nEND:VEVENT\r\nEND:VCALENDAR"}}"#,
        r#"{"op":"milestones","params":{}}"#,
    ] {
        let out = dispatch_json_command(payload);
        assert!(out.contains(r#""ok":true"#), "Expected ok for {payload}: {out}");
    }
    assert!(dispatch_json_command("not-json").contains(r#""ok":false"#));
    assert!(dispatch_json_command(r#"{"op":"unknown_op"}"#).contains(r#""ok":false"#));
    assert!(dispatch_json_command(r#"{"op":"calendar_add","params":{"date":"bad"}}"#).contains(r#""ok":false"#));
    assert!(dispatch_json_command(r#"{"op":"calendar_add","params":{"date":"bad-01-01"}}"#).contains(r#""ok":false"#));
    assert!(dispatch_json_command(r#"{"op":"calendar_add","params":{"date":"2026-bad-01"}}"#).contains(r#""ok":false"#));
    assert!(dispatch_json_command(r#"{"op":"calendar_add","params":{"date":"2026-01-bad"}}"#).contains(r#""ok":false"#));
    assert!(dispatch_json_command(r#"{"op":"calendar_add","params":{}}"#).contains(r#""ok":false"#));
    assert!(dispatch_json_command(r#"{"op":"store_list","params":{}}"#).contains(r#""ok":false"#));
    assert!(dispatch_json_command(r#"{"op":"store_delete","params":{"db_path":"x"}}"#).contains(r#""ok":false"#));
    assert!(dispatch_json_command(
        r#"{"op":"store_upsert","params":{"db_path":"","record":{"id":"mem1","title":"Mem","kind":"task","start_date":{"year":2026,"month":12,"day":5},"end_date":null,"tzid":null,"rrule":null,"exdates":[],"completed":true,"notes":""}}}"#
    )
    .contains(r#""ok":true"#));

    // Arithmetic / Pattern error edges
    assert!(diff_calendar_dates(CivilDate::new(2026, 13, 1), CivilDate::new(2026, 1, 1), false).is_err());
    assert!(diff_calendar_dates(CivilDate::new(2026, 3, 10), CivilDate::new(2026, 1, 15), true).unwrap().exact_days < 0);
    assert!(find_friday_the_13ths(2027, 2025).is_err());
    assert!(find_matching_calendar_years(2024, 2025, 2020).is_err());
    assert!(find_nth_weekday_in_month(2026, 2, 1, 6).is_err());
    assert!(find_nth_weekday_in_month(2026, 2, 8, 1).is_err());
    assert!(fiscal_and_academic_info(CivilDate::new(2026, 5, 1), 13, 9).is_err());
    let err = fiscal_and_academic_info(CivilDate::new(2026, 5, 1), 13, 9).unwrap_err();
    assert!(!err.to_string().is_empty());

    // Exercise BYMONTH + all BYDAY codes + UNTIL/EXDATE on weekly/monthly RRULE
    let wk_until = expand_rrule(
        CivilDate::new(2026, 3, 1),
        "FREQ=WEEKLY;BYDAY=TU,TH,SA,SU;BYMONTH=3;UNTIL=20260312",
        &[CivilDate::new(2026, 3, 10)],
        &[],
        30,
    )
    .unwrap();
    assert!(!wk_until.is_empty() && !wk_until.contains(&CivilDate::new(2026, 3, 10)));
    let mo_until = expand_rrule(
        CivilDate::new(2026, 3, 15),
        "FREQ=MONTHLY;BYMONTHDAY=15;BYMONTH=3,4;UNTIL=20260420",
        &[],
        &[],
        10,
    )
    .unwrap();
    assert_eq!(mo_until, vec![CivilDate::new(2026, 3, 15), CivilDate::new(2026, 4, 15)]);
    let mo_byday = expand_rrule(
        CivilDate::new(2026, 3, 16),
        "FREQ=MONTHLY;BYDAY=MO;BYMONTH=3,4;COUNT=2",
        &[],
        &[],
        10,
    )
    .unwrap();
    assert_eq!(mo_byday.len(), 2);
    let mo_default = expand_rrule(CivilDate::new(2026, 1, 15), "FREQ=MONTHLY;COUNT=2", &[], &[], 10).unwrap();
    assert_eq!(mo_default, vec![CivilDate::new(2026, 1, 15), CivilDate::new(2026, 2, 15)]);
    let yr_filter = expand_rrule(
        CivilDate::new(2024, 6, 1),
        "FREQ=YEARLY;BYMONTH=7;UNTIL=20260101",
        &[],
        &[],
        5,
    )
    .unwrap();
    assert!(yr_filter.is_empty());
    assert!(expand_rrule(CivilDate::new(2026, 1, 1), "INTERVAL=1", &[], &[], 5).is_err());
    assert!(expand_rrule(CivilDate::new(2026, 1, 1), "FREQ=DAILY;COUNT=abc", &[], &[], 5).is_err());
    assert!(expand_rrule(CivilDate::new(2026, 1, 1), "FREQ=DAILY;UNTIL=bad", &[], &[], 5).is_err());
}

#[test]
fn reference_sqlite_store_crud_and_ics_roundtrip() {
    let store = ChronoStore::open_in_memory().unwrap();
    let rec = ChronoRecord {
        id: "evt-1".into(),
        title: "Board Review".into(),
        kind: "event".into(),
        start_date: CivilDate::new(2026, 12, 4),
        end_date: Some(CivilDate::new(2026, 12, 5)),
        tzid: Some("UTC".into()),
        hour: 11,
        rrule: Some("FREQ=MONTHLY;COUNT=2".into()),
        exdates: vec![CivilDate::new(2027, 1, 4)],
        rdates: vec![CivilDate::new(2026, 12, 18)],
        completed: false,
        notes: "Audit notes".into(),
        meta: serde_json::json!({"category": "work", "minute": 30}),
    };
    store.upsert_record(&rec).unwrap();
    let list = store.list_records().unwrap();
    assert_eq!(list, vec![rec.clone()]);

    store.set_pref("themeId", "neon").unwrap();
    assert_eq!(store.get_pref("themeId").unwrap().as_deref(), Some("neon"));
    assert_eq!(store.get_pref("missing").unwrap(), None);
    assert_eq!(store.list_prefs().unwrap().get("themeId").map(String::as_str), Some("neon"));

    let exported = store.export_store_to_ics().unwrap();
    assert!(exported.contains("BEGIN:VCALENDAR") && exported.contains("Board Review"));

    assert!(store.delete_record("evt-1").unwrap());
    assert!(store.list_records().unwrap().is_empty());

    let imported = store.import_ics_into_store(&exported).unwrap();
    assert_eq!(imported, 1);
    assert_eq!(store.list_records().unwrap().len(), 1);

    // Exercise file-backed ChronoStore & JSON dispatcher store_* ops
    let temp_dir = std::env::temp_dir().join("chrono_ref_store_test");
    let db_path = temp_dir.join("chrono.db");
    let _ = std::fs::remove_dir_all(&temp_dir);
    let db_str = db_path.to_string_lossy().replace('\\', "\\\\");
    let up = dispatch_json_command(&format!(
        r#"{{"op":"store_upsert","params":{{"db_path":"{db_str}","record":{{"id":"f1","title":"Launch","kind":"milestone","start_date":{{"year":2026,"month":12,"day":4}},"end_date":null,"tzid":null,"rrule":null,"exdates":[],"completed":false,"notes":""}}}}}}"#
    ));
    assert!(up.contains(r#""ok":true"#), "{up}");
    let ls = dispatch_json_command(&format!(r#"{{"op":"store_list","params":{{"db_path":"{db_str}"}}}}"#));
    assert!(ls.contains("Launch"), "{ls}");
    let del = dispatch_json_command(&format!(r#"{{"op":"store_delete","params":{{"db_path":"{db_str}","id":"f1"}}}}"#));
    assert!(del.contains(r#""deleted":true"#), "{del}");
    let rep = dispatch_json_command(&format!(
        r#"{{"op":"store_replace","params":{{"db_path":"{db_str}","records":[{{"id":"r1","title":"Replaced","kind":"task","start_date":{{"year":2026,"month":12,"day":10}},"end_date":null,"tzid":null,"hour":15,"rrule":"FREQ=DAILY;COUNT=2","exdates":[],"rdates":[],"completed":false,"notes":""}}]}}}}"#
    ));
    assert!(rep.contains(r#""count":1"#), "{rep}");
    let pset = dispatch_json_command(&format!(
        r#"{{"op":"pref_set","params":{{"db_path":"{db_str}","key":"themeId","value":"glass"}}}}"#
    ));
    assert!(pset.contains(r#""saved":"themeId""#), "{pset}");
    let pget = dispatch_json_command(&format!(
        r#"{{"op":"pref_get","params":{{"db_path":"{db_str}","key":"themeId"}}}}"#
    ));
    assert!(pget.contains(r#""value":"glass""#), "{pget}");
    let plist = dispatch_json_command(&format!(
        r#"{{"op":"pref_list","params":{{"db_path":"{db_str}"}}}}"#
    ));
    assert!(plist.contains(r#""themeId":"glass""#), "{plist}");
    let rexp = dispatch_json_command(
        r#"{"op":"rrule_expand","params":{"dtstart":"2026-12-01","rrule":"FREQ=DAILY;COUNT=3","exdates":["2026-12-02",{"year":2026,"month":12,"day":3}],"rdates":["2026-12-10"],"max_instances":10}}"#,
    );
    assert!(rexp.contains(r#""day":1"#) && !rexp.contains(r#""day":2"#) && rexp.contains(r#""day":10"#), "{rexp}");
    for err_cmd in [
        r#"{"op":"rrule_expand","params":{"dtstart":"2026-12-01","exdates":["bad"]}}"#,
        r#"{"op":"store_replace","params":{}}"#,
        r#"{"op":"pref_set","params":{"db_path":"x"}}"#,
        r#"{"op":"pref_get","params":{"db_path":"x"}}"#,
        r#"{"op":"pref_list","params":{}}"#,
        r#"{"op":"ics_serialize","params":{"events":"bad"}}"#,
    ] {
        assert!(dispatch_json_command(err_cmd).contains(r#""ok":false"#), "{err_cmd}");
    }
    assert!(parse_ics("BEGIN:VEVENT\nSUMMARY:NoStart\nEND:VEVENT").is_err());
    let folded = parse_ics("BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:f1\r\nSUMMARY:Part1\r\n\tPart2\r\nDTSTART:20260501\r\nEND:VEVENT\r\nEND:VCALENDAR").unwrap();
    assert_eq!(folded[0].summary, "Part1Part2");
    assert!(julian_to_jdn(CivilDate::new(2026, 13, 1)).is_err());
    assert!(islamic_tabular_to_jdn(1446, 0, 1).is_err());
    assert!(hebrew_to_jdn(5785, 0, 1).is_err());
    let _ = std::fs::remove_dir_all(&temp_dir);
}
