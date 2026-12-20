pub mod arithmetic;
pub mod calendars;
pub mod ics;
pub mod patterns;
pub mod rrule;
#[cfg(not(target_arch = "wasm32"))]
pub mod store;
pub mod types;
pub mod tz;
pub mod workdays;

use crate::arithmetic::{add_calendar_delta, diff_calendar_dates, is_gregorian_leap_year};
use crate::calendars::{
    gregorian_to_iso_week, gregorian_to_jdn, jdn_to_hebrew, jdn_to_islamic_tabular, jdn_to_julian,
    lunar_info_from_jdn,
};
use crate::ics::{parse_ics, serialize_ics, IcsEvent};
use crate::patterns::{find_friday_the_13ths, verified_historical_milestones};
use crate::rrule::expand_rrule;
use crate::types::{CalendarDelta, CivilDate, Feb29Policy, MonthEndPolicy};
use crate::tz::add_calendar_days_vs_elapsed_seconds;
use crate::workdays::{count_business_days, WeekendConfig};
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::ffi::{CStr, CString};
use std::os::raw::c_char;

#[derive(Debug, Deserialize)]
pub struct EngineRequest {
    pub op: String,
    #[serde(default)]
    pub params: Value,
}

#[derive(Debug, Serialize)]
pub struct EngineResponse {
    pub ok: bool,
    pub result: Option<Value>,
    pub error: Option<String>,
}

fn parse_civil_str(s: &str) -> Result<CivilDate, String> {
    let parts: Vec<&str> = s.split('-').collect();
    if parts.len() != 3 {
        return Err(format!("Expected YYYY-MM-DD, got {s}"));
    }
    let y: i32 = parts[0].parse().map_err(|_| "Bad year".to_string())?;
    let m: u8 = parts[1].parse().map_err(|_| "Bad month".to_string())?;
    let d: u8 = parts[2].parse().map_err(|_| "Bad day".to_string())?;
    Ok(CivilDate::new(y, m, d))
}

fn parse_civil(v: &Value, key: &str) -> Result<CivilDate, String> {
    let s = v
        .get(key)
        .and_then(|x| x.as_str())
        .ok_or_else(|| format!("Missing date field: {key}"))?;
    parse_civil_str(s)
}

fn parse_civil_list(v: &Value, key: &str) -> Result<Vec<CivilDate>, String> {
    let Some(arr) = v.get(key).and_then(|x| x.as_array()) else {
        return Ok(Vec::new());
    };
    let mut out = Vec::with_capacity(arr.len());
    for item in arr {
        if let Some(s) = item.as_str() {
            out.push(parse_civil_str(s)?);
        } else {
            let d: CivilDate = serde_json::from_value(item.clone()).map_err(|e| e.to_string())?;
            out.push(d);
        }
    }
    Ok(out)
}

pub fn dispatch_json_command(req_json: &str) -> String {
    let req: EngineRequest = match serde_json::from_str(req_json) {
        Ok(r) => r,
        Err(e) => {
            return serde_json::to_string(&EngineResponse {
                ok: false,
                result: None,
                error: Some(format!("Invalid request JSON: {e}")),
            })
            .unwrap_or_default()
        }
    };

    let res = execute_op(&req.op, &req.params);
    let resp = match res {
        Ok(val) => EngineResponse {
            ok: true,
            result: Some(val),
            error: None,
        },
        Err(err) => EngineResponse {
            ok: false,
            result: None,
            error: Some(err),
        },
    };
    serde_json::to_string(&resp).unwrap_or_default()
}

fn execute_op(op: &str, p: &Value) -> Result<Value, String> {
    match op {
        "leap_check" => {
            let y = p.get("year").and_then(|v| v.as_i64()).unwrap_or(2024) as i32;
            Ok(json!({ "year": y, "is_leap": is_gregorian_leap_year(y) }))
        }
        "convert_calendars" => {
            let date = parse_civil(p, "date")?;
            let jdn = gregorian_to_jdn(date).map_err(|e| e.to_string())?;
            let (iso_y, iso_w, iso_d) = gregorian_to_iso_week(date).map_err(|e| e.to_string())?;
            let julian = jdn_to_julian(jdn);
            let hijri = jdn_to_islamic_tabular(jdn);
            let hebrew = jdn_to_hebrew(jdn);
            let lunar = lunar_info_from_jdn(jdn);
            Ok(json!({
                "jdn": jdn,
                "gregorian": date,
                "iso8601": { "year": iso_y, "week": iso_w, "weekday": iso_d },
                "julian": julian,
                "islamic_tabular": { "year": hijri.0, "month": hijri.1, "day": hijri.2 },
                "hebrew": { "year": hebrew.0, "month": hebrew.1, "day": hebrew.2 },
                "lunar": lunar
            }))
        }
        "calendar_add" => {
            let date = parse_civil(p, "date")?;
            let delta = CalendarDelta {
                years: p.get("years").and_then(|v| v.as_i64()).unwrap_or(0) as i32,
                months: p.get("months").and_then(|v| v.as_i64()).unwrap_or(0) as i32,
                days: p.get("days").and_then(|v| v.as_i64()).unwrap_or(0) as i32,
            };
            let out = add_calendar_delta(date, delta, MonthEndPolicy::Clamp, Feb29Policy::ClampFeb28)
                .map_err(|e| e.to_string())?;
            serde_json::to_value(out).map_err(|e| e.to_string())
        }
        "date_diff" => {
            let s = parse_civil(p, "start")?;
            let e = parse_civil(p, "end")?;
            let inc = p.get("inclusive").and_then(|v| v.as_bool()).unwrap_or(false);
            let bd = diff_calendar_dates(s, e, inc).map_err(|err| err.to_string())?;
            let bdays = count_business_days(s, e, inc, &WeekendConfig::default(), &[])
                .map_err(|err| err.to_string())?;
            Ok(json!({ "breakdown": bd, "business_days": bdays }))
        }
        "calendar_vs_elapsed" => {
            let tz = p.get("tz").and_then(|v| v.as_str()).unwrap_or("America/New_York");
            let date = parse_civil(p, "date")?;
            let hour = p.get("hour").and_then(|v| v.as_u64()).unwrap_or(12) as u32;
            let days = p.get("days").and_then(|v| v.as_i64()).unwrap_or(1) as i32;
            let res = add_calendar_days_vs_elapsed_seconds(tz, date, hour, 0, 0, days)
                .map_err(|e| e.to_string())?;
            serde_json::to_value(res).map_err(|e| e.to_string())
        }
        "patterns_friday13" => {
            let sy = p.get("start_year").and_then(|v| v.as_i64()).unwrap_or(2024) as i32;
            let ey = p.get("end_year").and_then(|v| v.as_i64()).unwrap_or(2027) as i32;
            let list = find_friday_the_13ths(sy, ey).map_err(|e| e.to_string())?;
            Ok(json!({ "dates": list }))
        }
        "rrule_expand" => {
            let start = parse_civil(p, "dtstart")?;
            let rule = p.get("rrule").and_then(|v| v.as_str()).unwrap_or("FREQ=DAILY;COUNT=3");
            let exdates = parse_civil_list(p, "exdates")?;
            let rdates = parse_civil_list(p, "rdates")?;
            let max_instances = p
                .get("max_instances")
                .and_then(|v| v.as_u64())
                .unwrap_or(100)
                .clamp(1, 1000) as usize;
            let list = expand_rrule(start, rule, &exdates, &rdates, max_instances)
                .map_err(|e| e.to_string())?;
            Ok(json!({ "occurrences": list }))
        }
        "ics_parse" => {
            let raw = p.get("ics").and_then(|v| v.as_str()).unwrap_or("");
            let evs = parse_ics(raw).map_err(|e| e.to_string())?;
            Ok(json!({ "events": evs }))
        }
        "ics_serialize" => {
            let evs: Vec<IcsEvent> = serde_json::from_value(
                p.get("events").cloned().unwrap_or_else(|| json!([])),
            )
            .map_err(|e| e.to_string())?;
            Ok(json!({ "ics": serialize_ics(&evs) }))
        }
        "milestones" => Ok(json!({ "milestones": verified_historical_milestones() })),
        #[cfg(not(target_arch = "wasm32"))]
        "store_upsert" => {
            let db_path = p.get("db_path").and_then(|v| v.as_str()).unwrap_or("");
            let rec: store::ChronoRecord = serde_json::from_value(
                p.get("record").cloned().unwrap_or_else(|| json!({})),
            )
            .map_err(|e| e.to_string())?;
            let st = if db_path.is_empty() {
                store::ChronoStore::open_in_memory()
            } else {
                store::ChronoStore::open(db_path)
            }
            .map_err(|e| e.to_string())?;
            st.upsert_record(&rec).map_err(|e| e.to_string())?;
            Ok(json!({ "saved": rec.id }))
        }
        #[cfg(not(target_arch = "wasm32"))]
        "store_list" => {
            let db_path = p.get("db_path").and_then(|v| v.as_str()).ok_or("Missing db_path")?;
            let st = store::ChronoStore::open(db_path).map_err(|e| e.to_string())?;
            let items = st.list_records().map_err(|e| e.to_string())?;
            Ok(json!({ "records": items }))
        }
        #[cfg(not(target_arch = "wasm32"))]
        "store_delete" => {
            let db_path = p.get("db_path").and_then(|v| v.as_str()).ok_or("Missing db_path")?;
            let id = p.get("id").and_then(|v| v.as_str()).ok_or("Missing id")?;
            let st = store::ChronoStore::open(db_path).map_err(|e| e.to_string())?;
            let deleted = st.delete_record(id).map_err(|e| e.to_string())?;
            Ok(json!({ "deleted": deleted }))
        }
        #[cfg(not(target_arch = "wasm32"))]
        "store_replace" => {
            let db_path = p.get("db_path").and_then(|v| v.as_str()).ok_or("Missing db_path")?;
            let recs: Vec<store::ChronoRecord> = serde_json::from_value(
                p.get("records").cloned().unwrap_or_else(|| json!([])),
            )
            .map_err(|e| e.to_string())?;
            let st = store::ChronoStore::open(db_path).map_err(|e| e.to_string())?;
            st.replace_records(&recs).map_err(|e| e.to_string())?;
            Ok(json!({ "count": recs.len() }))
        }
        #[cfg(not(target_arch = "wasm32"))]
        "pref_set" => {
            let db_path = p.get("db_path").and_then(|v| v.as_str()).ok_or("Missing db_path")?;
            let key = p.get("key").and_then(|v| v.as_str()).ok_or("Missing key")?;
            let value = p.get("value").and_then(|v| v.as_str()).ok_or("Missing value")?;
            let st = store::ChronoStore::open(db_path).map_err(|e| e.to_string())?;
            st.set_pref(key, value).map_err(|e| e.to_string())?;
            Ok(json!({ "saved": key }))
        }
        #[cfg(not(target_arch = "wasm32"))]
        "pref_get" => {
            let db_path = p.get("db_path").and_then(|v| v.as_str()).ok_or("Missing db_path")?;
            let key = p.get("key").and_then(|v| v.as_str()).ok_or("Missing key")?;
            let st = store::ChronoStore::open(db_path).map_err(|e| e.to_string())?;
            let value = st.get_pref(key).map_err(|e| e.to_string())?;
            Ok(json!({ "value": value }))
        }
        #[cfg(not(target_arch = "wasm32"))]
        "pref_list" => {
            let db_path = p.get("db_path").and_then(|v| v.as_str()).ok_or("Missing db_path")?;
            let st = store::ChronoStore::open(db_path).map_err(|e| e.to_string())?;
            let prefs = st.list_prefs().map_err(|e| e.to_string())?;
            Ok(json!({ "prefs": prefs }))
        }
        _ => Err(format!("Unknown op: {op}")),
    }
}

/// Evaluates a JSON request via C-ABI FFI for Flutter `dart:ffi`.
///
/// # Safety
/// `req_ptr` must be a valid NUL-terminated UTF-8 C string. The returned pointer must be freed
/// via `chrono_free_string`.
#[no_mangle]
pub unsafe extern "C" fn chrono_dispatch_json(req_ptr: *const c_char) -> *mut c_char {
    if req_ptr.is_null() {
        return std::ptr::null_mut();
    }
    let c_str = unsafe { CStr::from_ptr(req_ptr) };
    let input = c_str.to_string_lossy();
    let out = dispatch_json_command(&input);
    CString::new(out).map(|s| s.into_raw()).unwrap_or(std::ptr::null_mut())
}

/// Frees a C string previously allocated by `chrono_dispatch_json`.
///
/// # Safety
/// `ptr` must originate from `chrono_dispatch_json` or be null, and must not be freed twice.
#[no_mangle]
pub unsafe extern "C" fn chrono_free_string(ptr: *mut c_char) {
    if !ptr.is_null() {
        drop(unsafe { CString::from_raw(ptr) });
    }
}

/// Evaluates a JSON request via `wasm-bindgen` for Flutter Web WASM builds, reusing the exact
/// dispatcher exposed by C-ABI FFI (`chrono_dispatch_json`).
#[cfg(target_arch = "wasm32")]
#[wasm_bindgen::prelude::wasm_bindgen]
pub fn chrono_dispatch_json_wasm(req: &str) -> String {
    dispatch_json_command(req)
}
