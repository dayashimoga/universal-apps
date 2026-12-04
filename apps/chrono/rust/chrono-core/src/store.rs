use crate::ics::{parse_ics, serialize_ics, IcsEvent};
use crate::rrule::parse_compact_date;
use crate::types::{ChronoError, CivilDate};
use rusqlite::{params, Connection};
use serde::{Deserialize, Serialize};
use std::path::Path;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ChronoRecord {
    pub id: String,
    pub title: String,
    pub kind: String, // "event" | "task" | "deadline" | "milestone"
    pub start_date: CivilDate,
    pub end_date: Option<CivilDate>,
    pub tzid: Option<String>,
    pub rrule: Option<String>,
    pub exdates: Vec<CivilDate>,
    pub completed: bool,
    pub notes: String,
}

pub struct ChronoStore {
    conn: Connection,
}

impl ChronoStore {
    pub fn open<P: AsRef<Path>>(db_path: P) -> Result<Self, ChronoError> {
        if let Some(parent) = db_path.as_ref().parent() {
            if !parent.as_os_str().is_empty() {
                std::fs::create_dir_all(parent).map_err(|e| ChronoError(e.to_string()))?;
            }
        }
        let conn = Connection::open(db_path).map_err(|e| ChronoError(e.to_string()))?;
        let store = Self { conn };
        store.init_schema()?;
        Ok(store)
    }

    pub fn open_in_memory() -> Result<Self, ChronoError> {
        let conn = Connection::open_in_memory().map_err(|e| ChronoError(e.to_string()))?;
        let store = Self { conn };
        store.init_schema()?;
        Ok(store)
    }

    fn init_schema(&self) -> Result<(), ChronoError> {
        self.conn
            .execute_batch(
                "CREATE TABLE IF NOT EXISTS records (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    kind TEXT NOT NULL,
                    start_date TEXT NOT NULL,
                    end_date TEXT,
                    tzid TEXT,
                    rrule TEXT,
                    exdates_json TEXT NOT NULL,
                    completed INTEGER NOT NULL DEFAULT 0,
                    notes TEXT NOT NULL DEFAULT ''
                );",
            )
            .map_err(|e| ChronoError(e.to_string()))
    }

    pub fn upsert_record(&self, rec: &ChronoRecord) -> Result<(), ChronoError> {
        let start_s = format!("{:04}-{:02}-{:02}", rec.start_date.year, rec.start_date.month, rec.start_date.day);
        let end_s = rec
            .end_date
            .map(|d| format!("{:04}-{:02}-{:02}", d.year, d.month, d.day));
        let ex_json = serde_json::to_string(&rec.exdates).map_err(|e| ChronoError(e.to_string()))?;
        self.conn
            .execute(
                "INSERT INTO records (id, title, kind, start_date, end_date, tzid, rrule, exdates_json, completed, notes)
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10)
                 ON CONFLICT(id) DO UPDATE SET
                   title=excluded.title, kind=excluded.kind, start_date=excluded.start_date,
                   end_date=excluded.end_date, tzid=excluded.tzid, rrule=excluded.rrule,
                   exdates_json=excluded.exdates_json, completed=excluded.completed, notes=excluded.notes",
                params![
                    rec.id,
                    rec.title,
                    rec.kind,
                    start_s,
                    end_s,
                    rec.tzid,
                    rec.rrule,
                    ex_json,
                    if rec.completed { 1 } else { 0 },
                    rec.notes,
                ],
            )
            .map_err(|e| ChronoError(e.to_string()))?;
        Ok(())
    }

    pub fn list_records(&self) -> Result<Vec<ChronoRecord>, ChronoError> {
        let mut stmt = self
            .conn
            .prepare(
                "SELECT id, title, kind, start_date, end_date, tzid, rrule, exdates_json, completed, notes
                 FROM records ORDER BY start_date ASC, id ASC",
            )
            .map_err(|e| ChronoError(e.to_string()))?;
        let rows = stmt
            .query_map([], |row| {
                let start_s: String = row.get(3)?;
                let end_s: Option<String> = row.get(4)?;
                let ex_json: String = row.get(7)?;
                let comp_i: i64 = row.get(8)?;
                Ok(ChronoRecord {
                    id: row.get(0)?,
                    title: row.get(1)?,
                    kind: row.get(2)?,
                    start_date: parse_compact_date(&start_s).unwrap_or(CivilDate::new(2026, 1, 1)),
                    end_date: end_s.and_then(|s| parse_compact_date(&s).ok()),
                    tzid: row.get(5)?,
                    rrule: row.get(6)?,
                    exdates: serde_json::from_str(&ex_json).unwrap_or_default(),
                    completed: comp_i != 0,
                    notes: row.get(9)?,
                })
            })
            .map_err(|e| ChronoError(e.to_string()))?;
        let mut out = Vec::new();
        for r in rows {
            out.push(r.map_err(|e| ChronoError(e.to_string()))?);
        }
        Ok(out)
    }

    pub fn delete_record(&self, id: &str) -> Result<bool, ChronoError> {
        let changed = self
            .conn
            .execute("DELETE FROM records WHERE id = ?1", params![id])
            .map_err(|e| ChronoError(e.to_string()))?;
        Ok(changed > 0)
    }

    pub fn import_ics_into_store(&self, raw_ics: &str) -> Result<usize, ChronoError> {
        let events = parse_ics(raw_ics)?;
        let count = events.len();
        for ev in events {
            self.upsert_record(&ChronoRecord {
                id: ev.uid,
                title: ev.summary,
                kind: "event".into(),
                start_date: ev.dtstart,
                end_date: ev.dtend,
                tzid: ev.tzid,
                rrule: ev.rrule,
                exdates: ev.exdates,
                completed: false,
                notes: ev.description.unwrap_or_default(),
            })?;
        }
        Ok(count)
    }

    pub fn export_store_to_ics(&self) -> Result<String, ChronoError> {
        let recs = self.list_records()?;
        let evs: Vec<IcsEvent> = recs
            .into_iter()
            .map(|r| IcsEvent {
                uid: r.id,
                summary: r.title,
                dtstart: r.start_date,
                dtend: r.end_date,
                tzid: r.tzid,
                rrule: r.rrule,
                exdates: r.exdates,
                description: if r.notes.is_empty() { None } else { Some(r.notes) },
            })
            .collect();
        Ok(serialize_ics(&evs))
    }
}
