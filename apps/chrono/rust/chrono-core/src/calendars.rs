use crate::arithmetic::validate_gregorian;
use crate::types::{ChronoError, CivilDate, LunarInfo};

pub const GREGORIAN_REFORM_JDN: i64 = 2299161; // 1582-10-15 Gregorian (after 1582-10-04 Julian)
const ISLAMIC_EPOCH_JDN: i64 = 1948440; // Civil epoch: Thursday July 16, 622 CE Julian
const HEBREW_EPOCH_JDN: i64 = 347998; // Exact R.D.(-1373427) + 1721425 epoch for Tishri 1 AM 1

/// Howard Hinnant civil-from-days / days-from-civil shifted to JDN (exact for all proleptic years).
pub fn gregorian_to_jdn(date: CivilDate) -> Result<i64, ChronoError> {
    validate_gregorian(date)?;
    let y = date.year as i64 - if date.month <= 2 { 1 } else { 0 };
    let era = y.div_euclid(400);
    let yoe = y.rem_euclid(400);
    let m = date.month as i64;
    let doy = (153 * (m + if m > 2 { -3 } else { 9 }) + 2) / 5 + (date.day as i64) - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    let days_since_unix = era * 146097 + doe - 719468;
    Ok(days_since_unix + 2440588)
}

pub fn jdn_to_gregorian(jdn: i64) -> Result<CivilDate, ChronoError> {
    let z = (jdn - 2440588) + 719468;
    let era = z.div_euclid(146097);
    let doe = z.rem_euclid(146097);
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = mp + if mp < 10 { 3 } else { -9 };
    let final_y = y + if m <= 2 { 1 } else { 0 };
    CivilDate::new(final_y as i32, m as u8, d as u8)
        .checked_validated()
}

trait CheckedCivil {
    fn checked_validated(self) -> Result<CivilDate, ChronoError>;
}

impl CheckedCivil for CivilDate {
    fn checked_validated(self) -> Result<CivilDate, ChronoError> {
        validate_gregorian(self)?;
        Ok(self)
    }
}

/// 0 = Monday .. 6 = Sunday (ISO-8601 weekday minus 1)
pub fn weekday_mon0_from_jdn(jdn: i64) -> u8 {
    jdn.rem_euclid(7) as u8
}

/// ISO-8601 weekday: 1 = Monday .. 7 = Sunday
pub fn iso_weekday_from_jdn(jdn: i64) -> u8 {
    weekday_mon0_from_jdn(jdn) + 1
}

pub fn gregorian_to_iso_week(date: CivilDate) -> Result<(i32, u8, u8), ChronoError> {
    let jdn = gregorian_to_jdn(date)?;
    let dow = iso_weekday_from_jdn(jdn);
    let thursday_jdn = jdn + (4 - dow as i64);
    let thursday = jdn_to_gregorian(thursday_jdn)?;
    let iso_year = thursday.year;
    let jan4_jdn = gregorian_to_jdn(CivilDate::new(iso_year, 1, 4))?;
    let week1_mon_jdn = jan4_jdn - (iso_weekday_from_jdn(jan4_jdn) as i64 - 1);
    let iso_week = ((jdn - week1_mon_jdn) / 7 + 1) as u8;
    Ok((iso_year, iso_week, dow))
}

pub fn julian_to_jdn(date: CivilDate) -> Result<i64, ChronoError> {
    let leap = date.year.rem_euclid(4) == 0;
    let max_d = match date.month {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        2 => if leap { 29 } else { 28 },
        _ => return Err(ChronoError(format!("Invalid Julian month: {}", date.month))),
    };
    if date.day == 0 || date.day > max_d {
        return Err(ChronoError(format!("Invalid Julian day {}", date.day)));
    }
    let y = date.year as i64 - if date.month <= 2 { 1 } else { 0 };
    let m = date.month as i64;
    let doy = (153 * (m + if m > 2 { -3 } else { 9 }) + 2) / 5 + (date.day as i64) - 1;
    let cycle = y.div_euclid(4);
    let yoc = y.rem_euclid(4);
    Ok(cycle * 1461 + yoc * 365 + doy + 1721118)
}

pub fn jdn_to_julian(jdn: i64) -> CivilDate {
    let z = jdn - 1721118;
    let cycle = z.div_euclid(1461);
    let doc = z.rem_euclid(1461);
    let yoc = (doc - doc / 1460) / 365;
    let doy = doc - yoc * 365;
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = mp + if mp < 10 { 3 } else { -9 };
    let y = cycle * 4 + yoc + if m <= 2 { 1 } else { 0 };
    CivilDate::new(y as i32, m as u8, d as u8)
}

/// Historical Julian-to-Gregorian cutover resolver (Oct 4, 1582 Julian -> Oct 15, 1582 Gregorian).
pub fn historical_to_jdn(date: CivilDate) -> Result<i64, ChronoError> {
    if date.year == 1582 && date.month == 10 && (5..=14).contains(&date.day) {
        return Err(ChronoError("1582-10-05..1582-10-14 skipped by Gregorian reform".into()));
    }
    if (date.year, date.month, date.day) >= (1582, 10, 15) {
        gregorian_to_jdn(date)
    } else {
        julian_to_jdn(date)
    }
}

/// Tabular Islamic (Hijri) Calendar <-> JDN (30-year leap cycle).
pub fn islamic_tabular_to_jdn(year: i32, month: u8, day: u8) -> Result<i64, ChronoError> {
    if !(1..=12).contains(&month) || !(1..=30).contains(&day) {
        return Err(ChronoError("Invalid Islamic date bounds".into()));
    }
    let y = year as i64;
    let m = month as i64;
    Ok(day as i64
        + (29.5 * (m - 1) as f64).ceil() as i64
        + (y - 1) * 354
        + (3 + 11 * y).div_euclid(30)
        + ISLAMIC_EPOCH_JDN
        - 1)
}

pub fn jdn_to_islamic_tabular(jdn: i64) -> (i32, u8, u8) {
    let year = ((30 * (jdn - ISLAMIC_EPOCH_JDN) + 10646).div_euclid(10631)) as i32;
    let first_of_year = islamic_tabular_to_jdn(year, 1, 1).unwrap_or(jdn);
    let prior_days = jdn - first_of_year;
    let approx_m = ((prior_days as f64 + 0.5) / 29.5) as i64 + 1;
    let month = approx_m.clamp(1, 12) as u8;
    let mut start_m = islamic_tabular_to_jdn(year, month, 1).unwrap_or(jdn);
    let mut m_adj = month;
    if start_m > jdn && m_adj > 1 {
        m_adj -= 1;
        start_m = islamic_tabular_to_jdn(year, m_adj, 1).unwrap_or(jdn);
    }
    let day = (jdn - start_m + 1).max(1) as u8;
    (year, m_adj, day)
}

pub fn hebrew_leap_year(year: i32) -> bool {
    (7 * (year as i64) + 1).rem_euclid(19) < 7
}

fn hebrew_months_in_year(year: i32) -> u8 {
    if hebrew_leap_year(year) { 13 } else { 12 }
}

fn hebrew_calendar_elapsed_days(year: i32) -> i64 {
    let y = year as i64;
    let months = (235 * y - 234).div_euclid(19);
    let parts = 12084 + 13753 * months;
    let mut day = months * 29 + parts.div_euclid(25920);
    if (3 * (day + 1)).rem_euclid(7) < 3 {
        day += 1;
    }
    day
}

fn hebrew_new_year_delay(year: i32) -> i64 {
    let ny0 = hebrew_calendar_elapsed_days(year - 1);
    let ny1 = hebrew_calendar_elapsed_days(year);
    let ny2 = hebrew_calendar_elapsed_days(year + 1);
    if ny2 - ny1 == 356 {
        2
    } else if ny1 - ny0 == 382 {
        1
    } else {
        0
    }
}

pub fn hebrew_tishri1_jdn(year: i32) -> i64 {
    HEBREW_EPOCH_JDN + hebrew_calendar_elapsed_days(year) + hebrew_new_year_delay(year)
}

pub fn hebrew_year_days(year: i32) -> i64 {
    hebrew_tishri1_jdn(year + 1) - hebrew_tishri1_jdn(year)
}

/// Hebrew month uses astronomical order starting Nisan=1 .. Adar=12 (Adar II=13 in leap), or Tishri=7.
pub fn hebrew_to_jdn(year: i32, month: u8, day: u8) -> Result<i64, ChronoError> {
    let max_m = hebrew_months_in_year(year);
    if month == 0 || month > max_m || day == 0 || day > 30 {
        return Err(ChronoError("Invalid Hebrew date".into()));
    }
    let yd = hebrew_year_days(year);
    let long_cheshvan = yd % 10 == 5;
    let short_kislev = yd % 10 == 3;
    let month_len = |m: u8| -> i64 {
        match m {
            2 | 4 | 6 | 10 | 13 => 29,
            12 => if hebrew_leap_year(year) { 30 } else { 29 },
            8 if long_cheshvan => 30,
            8 => 29,
            9 if short_kislev => 29,
            9 => 30,
            _ => 30,
        }
    };
    let mut jdn = hebrew_tishri1_jdn(year) + (day as i64) - 1;
    if month < 7 {
        for m in 7..=max_m {
            jdn += month_len(m);
        }
        for m in 1..month {
            jdn += month_len(m);
        }
    } else {
        for m in 7..month {
            jdn += month_len(m);
        }
    }
    Ok(jdn)
}

pub fn jdn_to_hebrew(jdn: i64) -> (i32, u8, u8) {
    let approx = ((jdn - HEBREW_EPOCH_JDN) as f64 / 365.2468) as i32 + 1;
    let mut year = approx - 1;
    while hebrew_tishri1_jdn(year + 1) <= jdn {
        year += 1;
    }
    let start_m = if jdn < hebrew_to_jdn(year, 1, 1).unwrap_or(jdn + 1) { 7 } else { 1 };
    let mut month = start_m;
    let max_m = hebrew_months_in_year(year);
    while month < max_m {
        let next_m = if month == max_m { 1 } else { month + 1 };
        let next_jdn = hebrew_to_jdn(year, next_m, 1).unwrap_or(jdn + 1);
        if jdn < next_jdn {
            break;
        }
        month = next_m;
    }
    let day = (jdn - hebrew_to_jdn(year, month, 1).unwrap_or(jdn) + 1) as u8;
    (year, month, day)
}

pub fn lunar_info_from_jdn(jdn: i64) -> LunarInfo {
    const SYNODIC_MONTH: f64 = 29.530588853;
    const NEW_MOON_EPOCH_JDN: f64 = 2451550.2597;
    let elapsed = (jdn as f64) - NEW_MOON_EPOCH_JDN;
    let cycle = (elapsed / SYNODIC_MONTH).rem_euclid(1.0);
    let age = cycle * SYNODIC_MONTH;
    let illum = 0.5 * (1.0 - (cycle * std::f64::consts::TAU).cos()) * 100.0;
    let phase = if age < 1.8 || age > SYNODIC_MONTH - 1.8 {
        "New Moon"
    } else if age < 5.5 {
        "Waxing Crescent"
    } else if age < 9.2 {
        "First Quarter"
    } else if age < 13.0 {
        "Waxing Gibbous"
    } else if age < 16.6 {
        "Full Moon"
    } else if age < 20.3 {
        "Waning Gibbous"
    } else if age < 24.0 {
        "Last Quarter"
    } else {
        "Waning Crescent"
    };
    LunarInfo {
        jdn,
        lunation_age_days: (age * 100.0).round() / 100.0,
        illumination_pct: (illum * 10.0).round() / 10.0,
        phase_name: phase.into(),
        is_approximate: true,
    }
}
