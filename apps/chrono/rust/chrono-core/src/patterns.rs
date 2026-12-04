use crate::arithmetic::{days_in_gregorian_month, is_gregorian_leap_year};
use crate::calendars::{gregorian_to_jdn, iso_weekday_from_jdn, jdn_to_gregorian};
use crate::types::{ChronoError, CivilDate, HistoricalMilestone};

pub fn find_friday_the_13ths(start_year: i32, end_year: i32) -> Result<Vec<CivilDate>, ChronoError> {
    if start_year > end_year {
        return Err(ChronoError("start_year must be <= end_year".into()));
    }
    let mut out = Vec::new();
    for year in start_year..=end_year {
        for month in 1..=12u8 {
            let d = CivilDate::new(year, month, 13);
            let jdn = gregorian_to_jdn(d)?;
            if iso_weekday_from_jdn(jdn) == 5 {
                out.push(d);
            }
        }
    }
    Ok(out)
}

pub fn find_nth_weekday_in_month(
    year: i32,
    month: u8,
    weekday_iso: u8,
    nth: i8,
) -> Result<CivilDate, ChronoError> {
    if !(1..=7).contains(&weekday_iso) || nth == 0 {
        return Err(ChronoError("Invalid weekday_iso or nth value".into()));
    }
    let max_d = days_in_gregorian_month(year, month)?;
    if nth > 0 {
        let first_jdn = gregorian_to_jdn(CivilDate::new(year, month, 1))?;
        let first_dow = iso_weekday_from_jdn(first_jdn) as i64;
        let offset = (weekday_iso as i64 - first_dow).rem_euclid(7) + ((nth as i64 - 1) * 7);
        let parsed = jdn_to_gregorian(first_jdn + offset)?;
        if parsed.month != month {
            return Err(ChronoError("Requested nth weekday exceeds month length".into()));
        }
        Ok(parsed)
    } else {
        let last_jdn = gregorian_to_jdn(CivilDate::new(year, month, max_d))?;
        let last_dow = iso_weekday_from_jdn(last_jdn) as i64;
        let offset = (last_dow - weekday_iso as i64).rem_euclid(7) + ((-(nth as i64) - 1) * 7);
        let parsed = jdn_to_gregorian(last_jdn - offset)?;
        if parsed.month != month {
            return Err(ChronoError("Requested nth weekday precedes month start".into()));
        }
        Ok(parsed)
    }
}

pub fn find_matching_calendar_years(
    reference_year: i32,
    search_start: i32,
    search_end: i32,
) -> Result<Vec<i32>, ChronoError> {
    if search_start > search_end {
        return Err(ChronoError("search_start must be <= search_end".into()));
    }
    let ref_dow = iso_weekday_from_jdn(gregorian_to_jdn(CivilDate::new(reference_year, 1, 1))?);
    let ref_leap = is_gregorian_leap_year(reference_year);
    let mut matches = Vec::new();
    for y in search_start..=search_end {
        if y == reference_year {
            continue;
        }
        let dow = iso_weekday_from_jdn(gregorian_to_jdn(CivilDate::new(y, 1, 1))?);
        if dow == ref_dow && is_gregorian_leap_year(y) == ref_leap {
            matches.push(y);
        }
    }
    Ok(matches)
}

/// Returns `[Mon, Tue, Wed, Thu, Fri, Sat, Sun]` counts inclusive from `start` to `end`.
pub fn weekday_distribution(start: CivilDate, end: CivilDate) -> Result<[u64; 7], ChronoError> {
    let j1 = gregorian_to_jdn(start)?;
    let j2 = gregorian_to_jdn(end)?;
    let (lo, hi) = if j1 <= j2 { (j1, j2) } else { (j2, j1) };
    let total_days = (hi - lo + 1) as u64;
    let full_weeks = total_days / 7;
    let rem = total_days % 7;
    let mut counts = [full_weeks; 7];
    let start_idx = (iso_weekday_from_jdn(lo) - 1) as usize;
    for k in 0..rem as usize {
        counts[(start_idx + k) % 7] += 1;
    }
    Ok(counts)
}

pub fn verified_historical_milestones() -> Vec<HistoricalMilestone> {
    vec![
        HistoricalMilestone {
            date: "1582-10-15".into(),
            title: "Gregorian Calendar Reform".into(),
            category: "calendar_reform".into(),
        },
        HistoricalMilestone {
            date: "1752-09-14".into(),
            title: "British Empire Gregorian Adoption".into(),
            category: "calendar_reform".into(),
        },
        HistoricalMilestone {
            date: "1970-01-01".into(),
            title: "Unix Epoch (1970-01-01T00:00:00Z)".into(),
            category: "timekeeping".into(),
        },
        HistoricalMilestone {
            date: "1972-01-01".into(),
            title: "Coordinated Universal Time (UTC) Leap Second Era Begins".into(),
            category: "timekeeping".into(),
        },
        HistoricalMilestone {
            date: "2000-02-29".into(),
            title: "400-Year Gregorian Leap Century Exception".into(),
            category: "astronomical_rule".into(),
        },
    ]
}
