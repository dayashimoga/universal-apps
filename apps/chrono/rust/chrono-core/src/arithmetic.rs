use crate::calendars::{gregorian_to_jdn, jdn_to_gregorian};
use crate::types::{
    CalendarDelta, ChronoError, CivilDate, DateDiffBreakdown, ExactDuration, Feb29Policy,
    MonthEndPolicy,
};
use serde::{Deserialize, Serialize};

pub fn is_gregorian_leap_year(year: i32) -> bool {
    let m4 = year.rem_euclid(4) == 0;
    let m100 = year.rem_euclid(100) == 0;
    let m400 = year.rem_euclid(400) == 0;
    (m4 && !m100) || m400
}

pub fn days_in_gregorian_month(year: i32, month: u8) -> Result<u8, ChronoError> {
    match month {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => Ok(31),
        4 | 6 | 9 | 11 => Ok(30),
        2 => Ok(if is_gregorian_leap_year(year) { 29 } else { 28 }),
        _ => Err(ChronoError(format!("Invalid Gregorian month: {month}"))),
    }
}

pub fn validate_gregorian(date: CivilDate) -> Result<(), ChronoError> {
    let max_d = days_in_gregorian_month(date.year, date.month)?;
    if date.day == 0 || date.day > max_d {
        return Err(ChronoError(format!(
            "Invalid Gregorian day {} for {}-{:02} (max {})",
            date.day, date.year, date.month, max_d
        )));
    }
    Ok(())
}

pub fn add_calendar_delta(
    date: CivilDate,
    delta: CalendarDelta,
    me_policy: MonthEndPolicy,
    feb29_policy: Feb29Policy,
) -> Result<CivilDate, ChronoError> {
    validate_gregorian(date)?;

    let total_months = (date.year as i64) * 12 + (date.month as i64 - 1) + (delta.years as i64) * 12 + (delta.months as i64);
    let target_year = total_months.div_euclid(12) as i32;
    let target_month = (total_months.rem_euclid(12) + 1) as u8;
    let orig_last = days_in_gregorian_month(date.year, date.month)?;
    let target_last = days_in_gregorian_month(target_year, target_month)?;

    let mut adjusted = if date.month == 2 && date.day == 29 && delta.years != 0 && delta.months == 0 && !is_gregorian_leap_year(target_year) {
        match feb29_policy {
            Feb29Policy::ClampFeb28 => CivilDate::new(target_year, 2, 28),
            Feb29Policy::RollMar01 => CivilDate::new(target_year, 3, 1),
            Feb29Policy::StrictError => {
                return Err(ChronoError(format!("Feb 29 invalid in non-leap year {target_year}")));
            }
        }
    } else if date.day > target_last {
        match me_policy {
            MonthEndPolicy::Clamp | MonthEndPolicy::PreserveEndOfMonth => {
                CivilDate::new(target_year, target_month, target_last)
            }
            MonthEndPolicy::Overflow => {
                let overflow_days = (date.day - target_last) as i64;
                let base_jdn = gregorian_to_jdn(CivilDate::new(target_year, target_month, target_last))?;
                jdn_to_gregorian(base_jdn + overflow_days)?
            }
        }
    } else if me_policy == MonthEndPolicy::PreserveEndOfMonth && date.day == orig_last {
        CivilDate::new(target_year, target_month, target_last)
    } else {
        CivilDate::new(target_year, target_month, date.day)
    };

    if delta.days != 0 {
        let jdn = gregorian_to_jdn(adjusted)? + (delta.days as i64);
        adjusted = jdn_to_gregorian(jdn)?;
    }
    Ok(adjusted)
}

pub fn add_exact_duration(utc_epoch_seconds: i64, duration: ExactDuration) -> i64 {
    utc_epoch_seconds.saturating_add(duration.seconds)
}

pub fn diff_calendar_dates(
    start: CivilDate,
    end: CivilDate,
    inclusive: bool,
) -> Result<DateDiffBreakdown, ChronoError> {
    let j1 = gregorian_to_jdn(start)?;
    let j2 = gregorian_to_jdn(end)?;
    let exact_days = j2 - j1;
    let sign = if exact_days < 0 { -1 } else { 1 };
    let (a, b) = if exact_days >= 0 { (start, end) } else { (end, start) };

    let mut y = b.year - a.year;
    let mut m = b.month as i32 - a.month as i32;
    let mut d = b.day as i32 - a.day as i32;
    if d < 0 {
        m -= 1;
        let prev_m = if b.month == 1 { 12 } else { b.month - 1 };
        let prev_y = if b.month == 1 { b.year - 1 } else { b.year };
        d += days_in_gregorian_month(prev_y, prev_m)? as i32;
    }
    if m < 0 {
        y -= 1;
        m += 12;
    }

    let abs_days = exact_days.abs();
    let inc = if inclusive {
        if exact_days >= 0 { exact_days + 1 } else { exact_days - 1 }
    } else {
        exact_days
    };

    let sign_i32 = sign as i32;
    Ok(DateDiffBreakdown {
        exact_days,
        inclusive_days: inc,
        weeks: exact_days / 7,
        rem_days: (abs_days % 7) * sign,
        years: y * sign_i32,
        months: m * sign_i32,
        days: d * sign_i32,
    })
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct FiscalAcademicInfo {
    pub fiscal_year: i32,
    pub fiscal_quarter: u8,
    pub academic_year_label: String,
    pub day_of_year: u16,
}

pub fn fiscal_and_academic_info(
    date: CivilDate,
    fiscal_start_month: u8,
    academic_start_month: u8,
) -> Result<FiscalAcademicInfo, ChronoError> {
    validate_gregorian(date)?;
    if !(1..=12).contains(&fiscal_start_month) || !(1..=12).contains(&academic_start_month) {
        return Err(ChronoError("Start month must be between 1 and 12".into()));
    }
    let doy = (gregorian_to_jdn(date)? - gregorian_to_jdn(CivilDate::new(date.year, 1, 1))? + 1) as u16;
    let offset_m = (date.month as i32 - fiscal_start_month as i32).rem_euclid(12);
    let fiscal_quarter = (offset_m / 3 + 1) as u8;
    let fiscal_year = if date.month >= fiscal_start_month && fiscal_start_month > 1 {
        date.year + 1
    } else {
        date.year
    };
    let acad_start = if date.month >= academic_start_month {
        date.year
    } else {
        date.year - 1
    };
    Ok(FiscalAcademicInfo {
        fiscal_year,
        fiscal_quarter,
        academic_year_label: format!("{acad_start}-{}", acad_start + 1),
        day_of_year: doy,
    })
}
