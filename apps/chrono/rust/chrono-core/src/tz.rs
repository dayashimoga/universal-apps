use crate::arithmetic::add_calendar_delta;
use crate::types::{
    CalendarDelta, ChronoError, CivilDate, DstFoldPolicy, DstGapPolicy, ExactDuration, Feb29Policy,
    MonthEndPolicy,
};
use jiff::civil::{Date, DateTime, Time};
use jiff::tz::{AmbiguousOffset, TimeZone};
use jiff::{SignedDuration, Timestamp, ZonedDateTime};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ResolvedZonedTime {
    pub tz: String,
    pub utc_epoch_seconds: i64,
    pub utc_offset_seconds: i32,
    pub local_iso: String,
    pub status: String, // "unambiguous" | "gap_shifted" | "fold_resolved"
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct CalendarVsElapsedResult {
    pub calendar_result: ResolvedZonedTime,
    pub elapsed_result: ResolvedZonedTime,
    pub difference_seconds: i64,
}

fn parse_tz(tz_name: &str) -> Result<TimeZone, ChronoError> {
    TimeZone::get(tz_name).map_err(|_| ChronoError(format!("Unknown IANA timezone: {tz_name}")))
}

fn format_local_iso(z: &ZonedDateTime) -> String {
    format!("{}{}", z.datetime(), z.offset())
}

fn resolved_from_zoned(tz_name: &str, z: &ZonedDateTime, status: &str) -> ResolvedZonedTime {
    ResolvedZonedTime {
        tz: tz_name.into(),
        utc_epoch_seconds: z.timestamp().as_second(),
        utc_offset_seconds: z.offset().seconds(),
        local_iso: format_local_iso(z),
        status: status.into(),
    }
}

pub fn resolve_local_datetime(
    tz_name: &str,
    date: CivilDate,
    hour: u32,
    minute: u32,
    second: u32,
    gap_policy: DstGapPolicy,
    fold_policy: DstFoldPolicy,
) -> Result<ResolvedZonedTime, ChronoError> {
    let tz = parse_tz(tz_name)?;
    let year = i16::try_from(date.year)
        .map_err(|_| ChronoError("Year out of bounds for TZ resolution".into()))?;
    let month = i8::try_from(date.month)
        .map_err(|_| ChronoError("Invalid date for TZ resolution".into()))?;
    let day = i8::try_from(date.day)
        .map_err(|_| ChronoError("Invalid date for TZ resolution".into()))?;
    let nd =
        Date::new(year, month, day).map_err(|_| ChronoError("Invalid date for TZ resolution".into()))?;
    let h = i8::try_from(hour).map_err(|_| ChronoError("Invalid time of day".into()))?;
    let m = i8::try_from(minute).map_err(|_| ChronoError("Invalid time of day".into()))?;
    let s = i8::try_from(second).map_err(|_| ChronoError("Invalid time of day".into()))?;
    let nt = Time::new(h, m, s, 0).map_err(|_| ChronoError("Invalid time of day".into()))?;
    let ndt = DateTime::from_parts(nd, nt);

    let amb = tz.to_ambiguous_timestamp(ndt);
    match amb.offset() {
        AmbiguousOffset::Unambiguous { .. } => {
            let ts = amb.unambiguous().map_err(|e| ChronoError(e.to_string()))?;
            let z = ts.to_zoned_datetime(tz);
            Ok(resolved_from_zoned(tz_name, &z, "unambiguous"))
        }
        AmbiguousOffset::Fold { .. } => match fold_policy {
            DstFoldPolicy::Earlier => {
                let ts = amb.earlier().map_err(|e| ChronoError(e.to_string()))?;
                Ok(resolved_from_zoned(tz_name, &ts.to_zoned_datetime(tz), "fold_resolved"))
            }
            DstFoldPolicy::Later => {
                let ts = amb.later().map_err(|e| ChronoError(e.to_string()))?;
                Ok(resolved_from_zoned(tz_name, &ts.to_zoned_datetime(tz), "fold_resolved"))
            }
            DstFoldPolicy::StrictError => Err(ChronoError(format!(
                "Ambiguous DST fall-back time {ndt} in {tz_name}"
            ))),
        },
        AmbiguousOffset::Gap { .. } => match gap_policy {
            DstGapPolicy::StrictError => Err(ChronoError(format!(
                "Non-existent DST spring-forward gap time {ndt} in {tz_name}"
            ))),
            DstGapPolicy::ShiftForward | DstGapPolicy::ShiftBackward => {
                let step = if gap_policy == DstGapPolicy::ShiftForward { 60 } else { -60 };
                let mut probe = ndt;
                for _ in 0..180 {
                    probe = probe
                        .checked_add(SignedDuration::from_secs(step))
                        .map_err(|e| ChronoError(format!("DST probe overflow: {e}")))?;
                    let probe_amb = tz.to_ambiguous_timestamp(probe);
                    match probe_amb.offset() {
                        AmbiguousOffset::Unambiguous { .. } | AmbiguousOffset::Fold { .. } => {
                            let ts = probe_amb.earlier().map_err(|e| ChronoError(e.to_string()))?;
                            return Ok(resolved_from_zoned(
                                tz_name,
                                &ts.to_zoned_datetime(tz),
                                "gap_shifted",
                            ));
                        }
                        AmbiguousOffset::Gap { .. } => {}
                    }
                }
                Err(ChronoError("Failed to resolve DST gap within 3 hours".into()))
            }
        },
    }
}

pub fn add_calendar_days_vs_elapsed_seconds(
    tz_name: &str,
    start_date: CivilDate,
    hour: u32,
    minute: u32,
    second: u32,
    days: i32,
) -> Result<CalendarVsElapsedResult, ChronoError> {
    let start = resolve_local_datetime(
        tz_name,
        start_date,
        hour,
        minute,
        second,
        DstGapPolicy::ShiftForward,
        DstFoldPolicy::Earlier,
    )?;
    let target_date = add_calendar_delta(
        start_date,
        CalendarDelta { years: 0, months: 0, days },
        MonthEndPolicy::Clamp,
        Feb29Policy::ClampFeb28,
    )?;
    let cal_res = resolve_local_datetime(
        tz_name,
        target_date,
        hour,
        minute,
        second,
        DstGapPolicy::ShiftForward,
        DstFoldPolicy::Earlier,
    )?;

    let tz = parse_tz(tz_name)?;
    let dur = ExactDuration { seconds: (days as i64) * 86_400 };
    let elapsed_ts = start.utc_epoch_seconds + dur.seconds;
    let ts = Timestamp::from_second(elapsed_ts)
        .map_err(|_| ChronoError("Invalid UTC timestamp".into()))?;
    let z = ts.to_zoned_datetime(tz);
    let elapsed_res = resolved_from_zoned(tz_name, &z, "elapsed_exact");
    let diff = elapsed_res.utc_epoch_seconds - cal_res.utc_epoch_seconds;
    Ok(CalendarVsElapsedResult {
        calendar_result: cal_res,
        elapsed_result: elapsed_res,
        difference_seconds: diff,
    })
}

pub fn convert_epoch_across_zones(
    utc_epoch_seconds: i64,
    tz_names: &[String],
) -> Result<Vec<ResolvedZonedTime>, ChronoError> {
    let ts = Timestamp::from_second(utc_epoch_seconds)
        .map_err(|_| ChronoError("Timestamp conversion error".into()))?;
    let mut out = Vec::with_capacity(tz_names.len());
    for name in tz_names {
        let tz = parse_tz(name)?;
        let z = ts.to_zoned_datetime(tz);
        out.push(resolved_from_zoned(name, &z, "converted"));
    }
    Ok(out)
}
