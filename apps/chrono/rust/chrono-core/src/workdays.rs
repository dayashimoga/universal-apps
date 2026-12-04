use crate::arithmetic::{days_in_gregorian_month, validate_gregorian};
use crate::calendars::{gregorian_to_jdn, iso_weekday_from_jdn, jdn_to_gregorian};
use crate::types::{ChronoError, CivilDate};
use serde::{Deserialize, Serialize};
use std::collections::HashSet;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct WeekendConfig {
    pub weekend_iso_days: Vec<u8>, // 1=Mon..7=Sun; default [6, 7]
    pub first_day_of_week: u8,     // 1=Mon or 7=Sun
}

impl Default for WeekendConfig {
    fn default() -> Self {
        Self {
            weekend_iso_days: vec![6, 7],
            first_day_of_week: 1,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum HolidayRule {
    FixedDate {
        name: String,
        month: u8,
        day: u8,
        observed_shift: bool,
    },
    NthWeekday {
        name: String,
        month: u8,
        weekday_iso: u8,
        nth: i8, // >0 forward (1..5), -1 for last
    },
    ExactDate {
        name: String,
        date: CivilDate,
    },
}

pub fn resolve_holidays_for_year(
    year: i32,
    rules: &[HolidayRule],
) -> Result<HashSet<i64>, ChronoError> {
    let mut set = HashSet::new();
    for rule in rules {
        match rule {
            HolidayRule::FixedDate {
                month,
                day,
                observed_shift,
                ..
            } => {
                let d = CivilDate::new(year, *month, *day);
                if validate_gregorian(d).is_ok() {
                    let mut jdn = gregorian_to_jdn(d)?;
                    if *observed_shift {
                        let dow = iso_weekday_from_jdn(jdn);
                        if dow == 6 {
                            jdn -= 1; // Sat observed Fri
                        } else if dow == 7 {
                            jdn += 1; // Sun observed Mon
                        }
                    }
                    set.insert(jdn);
                }
            }
            HolidayRule::NthWeekday {
                month,
                weekday_iso,
                nth,
                ..
            } => {
                if *nth == 0 {
                    return Err(ChronoError("Holiday nth cannot be 0".into()));
                }
                let max_d = days_in_gregorian_month(year, *month)?;
                if *nth > 0 {
                    let first_jdn = gregorian_to_jdn(CivilDate::new(year, *month, 1))?;
                    let first_dow = iso_weekday_from_jdn(first_jdn) as i64;
                    let delta = (*weekday_iso as i64 - first_dow).rem_euclid(7);
                    let target = first_jdn + delta + ((*nth as i64 - 1) * 7);
                    let parsed = jdn_to_gregorian(target)?;
                    if parsed.month == *month {
                        set.insert(target);
                    }
                } else {
                    let last_jdn = gregorian_to_jdn(CivilDate::new(year, *month, max_d))?;
                    let last_dow = iso_weekday_from_jdn(last_jdn) as i64;
                    let delta = (last_dow - *weekday_iso as i64).rem_euclid(7);
                    let target = last_jdn - delta - ((-(*nth as i64) - 1) * 7);
                    let parsed = jdn_to_gregorian(target)?;
                    if parsed.month == *month {
                        set.insert(target);
                    }
                }
            }
            HolidayRule::ExactDate { date, .. } => {
                if date.year == year {
                    set.insert(gregorian_to_jdn(*date)?);
                }
            }
        }
    }
    Ok(set)
}

pub fn is_business_day_jdn(
    jdn: i64,
    weekends: &WeekendConfig,
    holidays: &HashSet<i64>,
) -> bool {
    let dow = iso_weekday_from_jdn(jdn);
    !weekends.weekend_iso_days.contains(&dow) && !holidays.contains(&jdn)
}

pub fn count_business_days(
    start: CivilDate,
    end: CivilDate,
    inclusive: bool,
    weekends: &WeekendConfig,
    rules: &[HolidayRule],
) -> Result<i64, ChronoError> {
    let j1 = gregorian_to_jdn(start)?;
    let j2 = gregorian_to_jdn(end)?;
    let (lo, hi, sign) = if j1 <= j2 { (j1, j2, 1i64) } else { (j2, j1, -1i64) };
    let lo_year = jdn_to_gregorian(lo)?.year;
    let hi_year = jdn_to_gregorian(hi)?.year;

    let mut holidays = HashSet::new();
    for y in lo_year..=hi_year {
        holidays.extend(resolve_holidays_for_year(y, rules)?);
    }

    let end_bound = if inclusive { hi } else { hi - 1 };
    let mut count = 0i64;
    if lo <= end_bound {
        for j in lo..=end_bound {
            if is_business_day_jdn(j, weekends, &holidays) {
                count += 1;
            }
        }
    }
    Ok(count * sign)
}

pub fn add_business_days(
    start: CivilDate,
    offset_days: i32,
    weekends: &WeekendConfig,
    rules: &[HolidayRule],
) -> Result<CivilDate, ChronoError> {
    let mut jdn = gregorian_to_jdn(start)?;
    if offset_days == 0 {
        return Ok(start);
    }
    if weekends.weekend_iso_days.len() >= 7 {
        return Err(ChronoError("All 7 days marked as weekend; no business days exist".into()));
    }
    let step = if offset_days > 0 { 1i64 } else { -1i64 };
    let mut remaining = offset_days.abs();
    let mut cached_year = start.year;
    let mut holidays = resolve_holidays_for_year(cached_year, rules)?;

    while remaining > 0 {
        jdn += step;
        let curr = jdn_to_gregorian(jdn)?;
        if curr.year != cached_year {
            cached_year = curr.year;
            holidays = resolve_holidays_for_year(cached_year, rules)?;
        }
        if is_business_day_jdn(jdn, weekends, &holidays) {
            remaining -= 1;
        }
    }
    jdn_to_gregorian(jdn)
}
