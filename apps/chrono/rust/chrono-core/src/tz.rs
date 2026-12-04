use crate::arithmetic::add_calendar_delta;
use crate::types::{
    CalendarDelta, ChronoError, CivilDate, DstFoldPolicy, DstGapPolicy, ExactDuration, Feb29Policy,
    MonthEndPolicy,
};
use chrono::{LocalResult, NaiveDate, NaiveDateTime, NaiveTime, Offset, TimeZone};
use chrono_tz::Tz;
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

fn parse_tz(tz_name: &str) -> Result<Tz, ChronoError> {
    tz_name
        .parse::<Tz>()
        .map_err(|_| ChronoError(format!("Unknown IANA timezone: {tz_name}")))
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
    let nd = NaiveDate::from_ymd_opt(date.year, date.month as u32, date.day as u32)
        .ok_or_else(|| ChronoError("Invalid date for TZ resolution".into()))?;
    let nt = NaiveTime::from_hms_opt(hour, minute, second)
        .ok_or_else(|| ChronoError("Invalid time of day".into()))?;
    let ndt = NaiveDateTime::new(nd, nt);

    match tz.from_local_datetime(&ndt) {
        LocalResult::Single(dt) => Ok(ResolvedZonedTime {
            tz: tz_name.into(),
            utc_epoch_seconds: dt.timestamp(),
            utc_offset_seconds: dt.offset().fix().local_minus_utc(),
            local_iso: dt.to_rfc3339(),
            status: "unambiguous".into(),
        }),
        LocalResult::Ambiguous(early, late) => match fold_policy {
            DstFoldPolicy::Earlier => Ok(ResolvedZonedTime {
                tz: tz_name.into(),
                utc_epoch_seconds: early.timestamp(),
                utc_offset_seconds: early.offset().fix().local_minus_utc(),
                local_iso: early.to_rfc3339(),
                status: "fold_resolved".into(),
            }),
            DstFoldPolicy::Later => Ok(ResolvedZonedTime {
                tz: tz_name.into(),
                utc_epoch_seconds: late.timestamp(),
                utc_offset_seconds: late.offset().fix().local_minus_utc(),
                local_iso: late.to_rfc3339(),
                status: "fold_resolved".into(),
            }),
            DstFoldPolicy::StrictError => Err(ChronoError(format!(
                "Ambiguous DST fall-back time {} in {tz_name}",
                ndt
            ))),
        },
        LocalResult::None => match gap_policy {
            DstGapPolicy::StrictError => Err(ChronoError(format!(
                "Non-existent DST spring-forward gap time {} in {tz_name}",
                ndt
            ))),
            DstGapPolicy::ShiftForward | DstGapPolicy::ShiftBackward => {
                let step = if gap_policy == DstGapPolicy::ShiftForward { 60 } else { -60 };
                let mut probe = ndt;
                for _ in 0..180 {
                    probe += chrono::Duration::seconds(step);
                    if let LocalResult::Single(dt) | LocalResult::Ambiguous(dt, _) =
                        tz.from_local_datetime(&probe)
                    {
                        return Ok(ResolvedZonedTime {
                            tz: tz_name.into(),
                            utc_epoch_seconds: dt.timestamp(),
                            utc_offset_seconds: dt.offset().fix().local_minus_utc(),
                            local_iso: dt.to_rfc3339(),
                            status: "gap_shifted".into(),
                        });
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
    let dt = tz
        .timestamp_opt(elapsed_ts, 0)
        .single()
        .ok_or_else(|| ChronoError("Invalid UTC timestamp".into()))?;
    let elapsed_res = ResolvedZonedTime {
        tz: tz_name.into(),
        utc_epoch_seconds: elapsed_ts,
        utc_offset_seconds: dt.offset().fix().local_minus_utc(),
        local_iso: dt.to_rfc3339(),
        status: "elapsed_exact".into(),
    };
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
    let mut out = Vec::with_capacity(tz_names.len());
    for name in tz_names {
        let tz = parse_tz(name)?;
        let dt = tz
            .timestamp_opt(utc_epoch_seconds, 0)
            .single()
            .ok_or_else(|| ChronoError("Timestamp conversion error".into()))?;
        out.push(ResolvedZonedTime {
            tz: name.clone(),
            utc_epoch_seconds,
            utc_offset_seconds: dt.offset().fix().local_minus_utc(),
            local_iso: dt.to_rfc3339(),
            status: "converted".into(),
        });
    }
    Ok(out)
}
