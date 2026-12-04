use crate::rrule::parse_compact_date;
use crate::types::{ChronoError, CivilDate};
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct IcsEvent {
    pub uid: String,
    pub summary: String,
    pub dtstart: CivilDate,
    pub dtend: Option<CivilDate>,
    pub tzid: Option<String>,
    pub rrule: Option<String>,
    pub exdates: Vec<CivilDate>,
    pub description: Option<String>,
}

fn unfold_ics_lines(raw: &str) -> Vec<String> {
    let normalized = raw.replace("\r\n", "\n");
    let mut out: Vec<String> = Vec::new();
    for line in normalized.lines() {
        if (line.starts_with(' ') || line.starts_with('\t')) && !out.is_empty() {
            if let Some(last) = out.last_mut() {
                last.push_str(&line[1..]);
            }
        } else {
            out.push(line.to_string());
        }
    }
    out
}

fn unescape_text(val: &str) -> String {
    val.replace("\\n", "\n")
        .replace("\\,", ",")
        .replace("\\;", ";")
        .replace("\\\\", "\\")
}

fn escape_text(val: &str) -> String {
    val.replace('\\', "\\\\")
        .replace(';', "\\;")
        .replace(',', "\\,")
        .replace('\n', "\\n")
}

pub fn parse_ics(raw_ics: &str) -> Result<Vec<IcsEvent>, ChronoError> {
    let lines = unfold_ics_lines(raw_ics);
    let mut events = Vec::new();
    let mut in_event = false;

    let mut uid = String::new();
    let mut summary = String::new();
    let mut dtstart: Option<CivilDate> = None;
    let mut dtend: Option<CivilDate> = None;
    let mut tzid: Option<String> = None;
    let mut rrule: Option<String> = None;
    let mut exdates: Vec<CivilDate> = Vec::new();
    let mut description: Option<String> = None;

    for line in lines {
        if line == "BEGIN:VEVENT" {
            in_event = true;
            uid.clear();
            summary.clear();
            dtstart = None;
            dtend = None;
            tzid = None;
            rrule = None;
            exdates.clear();
            description = None;
            continue;
        }
        if line == "END:VEVENT" {
            if in_event {
                let start = dtstart.ok_or_else(|| ChronoError("VEVENT missing DTSTART".into()))?;
                events.push(IcsEvent {
                    uid: if uid.is_empty() { "generated-uid".into() } else { uid.clone() },
                    summary: summary.clone(),
                    dtstart: start,
                    dtend,
                    tzid: tzid.clone(),
                    rrule: rrule.clone(),
                    exdates: exdates.clone(),
                    description: description.clone(),
                });
                in_event = false;
            }
            continue;
        }
        if !in_event {
            continue;
        }
        let Some((key_raw, val_raw)) = line.split_once(':') else {
            continue;
        };
        let mut parts = key_raw.split(';');
        let prop = parts.next().unwrap_or("");
        for param in parts {
            if let Some(tz) = param.strip_prefix("TZID=") {
                tzid = Some(tz.to_string());
            }
        }
        match prop {
            "UID" => uid = val_raw.trim().to_string(),
            "SUMMARY" => summary = unescape_text(val_raw.trim()),
            "DESCRIPTION" => description = Some(unescape_text(val_raw.trim())),
            "DTSTART" => dtstart = Some(parse_compact_date(val_raw.trim())?),
            "DTEND" => dtend = Some(parse_compact_date(val_raw.trim())?),
            "RRULE" => rrule = Some(val_raw.trim().to_string()),
            "EXDATE" => {
                for item in val_raw.split(',') {
                    if let Ok(d) = parse_compact_date(item.trim()) {
                        exdates.push(d);
                    }
                }
            }
            _ => {}
        }
    }
    Ok(events)
}

pub fn serialize_ics(events: &[IcsEvent]) -> String {
    let mut lines = vec![
        "BEGIN:VCALENDAR".to_string(),
        "VERSION:2.0".to_string(),
        "PRODID:-//universal-apps//Chrono//EN".to_string(),
    ];
    for ev in events {
        lines.push("BEGIN:VEVENT".into());
        lines.push(format!("UID:{}", ev.uid));
        lines.push(format!("SUMMARY:{}", escape_text(&ev.summary)));
        if let Some(tz) = &ev.tzid {
            lines.push(format!(
                "DTSTART;TZID={tz}:{:04}{:02}{:02}T090000",
                ev.dtstart.year, ev.dtstart.month, ev.dtstart.day
            ));
        } else {
            lines.push(format!(
                "DTSTART;VALUE=DATE:{:04}{:02}{:02}",
                ev.dtstart.year, ev.dtstart.month, ev.dtstart.day
            ));
        }
        if let Some(end_d) = ev.dtend {
            lines.push(format!(
                "DTEND;VALUE=DATE:{:04}{:02}{:02}",
                end_d.year, end_d.month, end_d.day
            ));
        }
        if let Some(r) = &ev.rrule {
            lines.push(format!("RRULE:{r}"));
        }
        if !ev.exdates.is_empty() {
            let joined: Vec<String> = ev
                .exdates
                .iter()
                .map(|d| format!("{:04}{:02}{:02}", d.year, d.month, d.day))
                .collect();
            lines.push(format!("EXDATE;VALUE=DATE:{}", joined.join(",")));
        }
        if let Some(desc) = &ev.description {
            lines.push(format!("DESCRIPTION:{}", escape_text(desc)));
        }
        lines.push("END:VEVENT".into());
    }
    lines.push("END:VCALENDAR".into());
    lines.join("\r\n") + "\r\n"
}
