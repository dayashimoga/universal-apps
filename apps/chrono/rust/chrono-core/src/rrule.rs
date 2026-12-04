use crate::arithmetic::{add_calendar_delta, days_in_gregorian_month};
use crate::calendars::{gregorian_to_jdn, iso_weekday_from_jdn, jdn_to_gregorian};
use crate::types::{CalendarDelta, ChronoError, CivilDate, Feb29Policy, MonthEndPolicy};
use serde::{Deserialize, Serialize};
use std::collections::BTreeSet;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub enum RRuleFreq {
    Daily,
    Weekly,
    Monthly,
    Yearly,
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RRuleSpec {
    pub freq: RRuleFreq,
    pub interval: u32,
    pub count: Option<usize>,
    pub until: Option<CivilDate>,
    pub byday: Vec<u8>,       // 1=Mon..7=Sun
    pub bymonthday: Vec<u8>,  // 1..31
    pub bymonth: Vec<u8>,     // 1..12
}

fn parse_weekday_code(tok: &str) -> Option<u8> {
    let clean = tok.trim_start_matches(|c: char| c.is_ascii_digit() || c == '+' || c == '-');
    match clean {
        "MO" => Some(1),
        "TU" => Some(2),
        "WE" => Some(3),
        "TH" => Some(4),
        "FR" => Some(5),
        "SA" => Some(6),
        "SU" => Some(7),
        _ => None,
    }
}

pub fn parse_compact_date(raw: &str) -> Result<CivilDate, ChronoError> {
    let date_part = raw.split('T').next().unwrap_or(raw).replace('-', "");
    if date_part.len() < 8 {
        return Err(ChronoError(format!("Invalid date token: {raw}")));
    }
    let y: i32 = date_part[0..4].parse().map_err(|_| ChronoError("Bad year".into()))?;
    let m: u8 = date_part[4..6].parse().map_err(|_| ChronoError("Bad month".into()))?;
    let d: u8 = date_part[6..8].parse().map_err(|_| ChronoError("Bad day".into()))?;
    Ok(CivilDate::new(y, m, d))
}

pub fn parse_rrule(rule: &str) -> Result<RRuleSpec, ChronoError> {
    let trimmed = rule.trim().trim_start_matches("RRULE:");
    let mut freq = None;
    let mut interval = 1u32;
    let mut count = None;
    let mut until = None;
    let mut byday = Vec::new();
    let mut bymonthday = Vec::new();
    let mut bymonth = Vec::new();

    for part in trimmed.split(';').filter(|s| !s.is_empty()) {
        let Some((k, v)) = part.split_once('=') else {
            return Err(ChronoError(format!("Malformed RRULE segment: {part}")));
        };
        match k {
            "FREQ" => {
                freq = Some(match v {
                    "DAILY" => RRuleFreq::Daily,
                    "WEEKLY" => RRuleFreq::Weekly,
                    "MONTHLY" => RRuleFreq::Monthly,
                    "YEARLY" => RRuleFreq::Yearly,
                    _ => return Err(ChronoError(format!("Unsupported FREQ: {v}"))),
                });
            }
            "INTERVAL" => {
                interval = v.parse::<u32>().map_err(|_| ChronoError("Invalid INTERVAL".into()))?.max(1);
            }
            "COUNT" => {
                count = Some(v.parse::<usize>().map_err(|_| ChronoError("Invalid COUNT".into()))?);
            }
            "UNTIL" => until = Some(parse_compact_date(v)?),
            "BYDAY" => {
                for tok in v.split(',') {
                    if let Some(dow) = parse_weekday_code(tok) {
                        byday.push(dow);
                    }
                }
            }
            "BYMONTHDAY" => {
                for tok in v.split(',') {
                    if let Ok(md) = tok.parse::<u8>() {
                        bymonthday.push(md);
                    }
                }
            }
            "BYMONTH" => {
                for tok in v.split(',') {
                    if let Ok(mo) = tok.parse::<u8>() {
                        bymonth.push(mo);
                    }
                }
            }
            _ => {}
        }
    }

    Ok(RRuleSpec {
        freq: freq.ok_or_else(|| ChronoError("RRULE missing FREQ".into()))?,
        interval,
        count,
        until,
        byday,
        bymonthday,
        bymonth,
    })
}

pub fn expand_rrule(
    dtstart: CivilDate,
    rule_str: &str,
    exdates: &[CivilDate],
    rdates: &[CivilDate],
    max_instances: usize,
) -> Result<Vec<CivilDate>, ChronoError> {
    let spec = parse_rrule(rule_str)?;
    let limit = spec.count.unwrap_or(max_instances).min(max_instances);
    let mut out = BTreeSet::new();
    let ex_set: BTreeSet<CivilDate> = exdates.iter().copied().collect();
    let mut generated = 0usize;
    let mut step_idx = 0i32;
    let start_jdn = gregorian_to_jdn(dtstart)?;

    while generated < limit && step_idx < 5000 {
        match spec.freq {
            RRuleFreq::Daily => {
                let d = jdn_to_gregorian(start_jdn + (step_idx as i64) * (spec.interval as i64))?;
                if spec.until.map(|u| d > u).unwrap_or(false) {
                    break;
                }
                if matches_filters(d, &spec) {
                    generated += 1;
                    if !ex_set.contains(&d) {
                        out.insert(d);
                    }
                }
            }
            RRuleFreq::Weekly => {
                let base_jdn = start_jdn + (step_idx as i64) * (spec.interval as i64) * 7;
                let base_d = jdn_to_gregorian(base_jdn)?;
                let week_mon_jdn = base_jdn - (iso_weekday_from_jdn(base_jdn) as i64 - 1);
                let target_days = if spec.byday.is_empty() {
                    vec![iso_weekday_from_jdn(start_jdn)]
                } else {
                    let mut v = spec.byday.clone();
                    v.sort_unstable();
                    v
                };
                for dow in target_days {
                    let cand = jdn_to_gregorian(week_mon_jdn + (dow as i64 - 1))?;
                    if cand < dtstart {
                        continue;
                    }
                    if spec.until.map(|u| cand > u).unwrap_or(false) {
                        step_idx = 5000;
                        break;
                    }
                    if generated >= limit {
                        break;
                    }
                    if spec.bymonth.is_empty() || spec.bymonth.contains(&cand.month) {
                        generated += 1;
                        if !ex_set.contains(&cand) {
                            out.insert(cand);
                        }
                    }
                }
                let _ = base_d;
            }
            RRuleFreq::Monthly => {
                let anchor = add_calendar_delta(
                    CivilDate::new(dtstart.year, dtstart.month, 1),
                    CalendarDelta {
                        years: 0,
                        months: step_idx * spec.interval as i32,
                        days: 0,
                    },
                    MonthEndPolicy::Clamp,
                    Feb29Policy::ClampFeb28,
                )?;
                let mdays = if spec.bymonthday.is_empty() {
                    vec![dtstart.day]
                } else {
                    spec.bymonthday.clone()
                };
                let max_d = days_in_gregorian_month(anchor.year, anchor.month)?;
                for md in mdays {
                    if md == 0 || md > max_d {
                        continue;
                    }
                    let cand = CivilDate::new(anchor.year, anchor.month, md);
                    if cand < dtstart {
                        continue;
                    }
                    if spec.until.map(|u| cand > u).unwrap_or(false) {
                        step_idx = 5000;
                        break;
                    }
                    if generated >= limit {
                        break;
                    }
                    if matches_filters(cand, &spec) {
                        generated += 1;
                        if !ex_set.contains(&cand) {
                            out.insert(cand);
                        }
                    }
                }
            }
            RRuleFreq::Yearly => {
                let cand = add_calendar_delta(
                    dtstart,
                    CalendarDelta {
                        years: step_idx * spec.interval as i32,
                        months: 0,
                        days: 0,
                    },
                    MonthEndPolicy::Clamp,
                    Feb29Policy::ClampFeb28,
                )?;
                if spec.until.map(|u| cand > u).unwrap_or(false) {
                    break;
                }
                if matches_filters(cand, &spec) {
                    generated += 1;
                    if !ex_set.contains(&cand) {
                        out.insert(cand);
                    }
                }
            }
        }
        step_idx += 1;
    }

    for r in rdates {
        if !ex_set.contains(r) {
            out.insert(*r);
        }
    }
    Ok(out.into_iter().collect())
}

fn matches_filters(d: CivilDate, spec: &RRuleSpec) -> bool {
    if !spec.bymonth.is_empty() && !spec.bymonth.contains(&d.month) {
        return false;
    }
    if !spec.byday.is_empty() {
        if let Ok(jdn) = gregorian_to_jdn(d) {
            let dow = iso_weekday_from_jdn(jdn);
            if !spec.byday.contains(&dow) {
                return false;
            }
        }
    }
    true
}
