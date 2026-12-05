use crate::ics::{parse_ics, serialize_ics, IcsEvent};
use crate::rrule::parse_compact_date;
use crate::types::{ChronoError, CivilDate};
use rusqlite::{params, Connection};
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;
use std::path::Path;

fn default_hour() -> u8 {
    9
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct ChronoRecord {
    pub id: String,
    pub title: String,
    pub kind: String, // "event" | "task" | "deadline" | "milestone"
    pub start_date: CivilDate,
    pub end_date: Option<CivilDate>,
    pub tzid: Option<String>,
    #[serde(default = "default_hour")]
    pub hour: u8,
    pub rrule: Option<String>,
    #[serde(default)]
    pub exdates: Vec<CivilDate>,
    #[serde(default)]
    pub rdates: Vec<CivilDate>,
    pub completed: bool,
    pub notes: String,
    #[serde(default)]
    pub meta: serde_json::Value,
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
                    hour INTEGER NOT NULL DEFAULT 9,
                    rrule TEXT,
                    exdates_json TEXT NOT NULL,
                    rdates_json TEXT NOT NULL DEFAULT '[]',
                    completed INTEGER NOT NULL DEFAULT 0,
                    notes TEXT NOT NULL DEFAULT '',
                    meta_json TEXT NOT NULL DEFAULT '{}'
                );
                CREATE TABLE IF NOT EXISTS preferences (
                    key TEXT PRIMARY KEY,
                    value TEXT NOT NULL
                );",
            )
            .map_err(|e| ChronoError(e.to_string()))?;
        // Idempotent column migration for databases created before V2.
        for ddl in [
            "ALTER TABLE records ADD COLUMN hour INTEGER NOT NULL DEFAULT 9",
            "ALTER TABLE records ADD COLUMN rdates_json TEXT NOT NULL DEFAULT '[]'",
            "ALTER TABLE records ADD COLUMN meta_json TEXT NOT NULL DEFAULT '{}'",
        ] {
            let _ = self.conn.execute(ddl, []);
        }
        Ok(())
    }

    pub fn upsert_record(&self, rec: &ChronoRecord) -> Result<(), ChronoError> {
        let start_s = format!("{:04}-{:02}-{:02}", rec.start_date.year, rec.start_date.month, rec.start_date.day);
        let end_s = rec
            .end_date
            .map(|d| format!("{:04}-{:02}-{:02}", d.year, d.month, d.day));
        let ex_json = serde_json::to_string(&rec.exdates).map_err(|e| ChronoError(e.to_string()))?;
        let r_json = serde_json::to_string(&rec.rdates).map_err(|e| ChronoError(e.to_string()))?;
        let meta_json = serde_json::to_string(&rec.meta).map_err(|e| ChronoError(e.to_string()))?;
        self.conn
            .execute(
                "INSERT INTO records (id, title, kind, start_date, end_date, tzid, hour, rrule, exdates_json, rdates_json, completed, notes, meta_json)
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13)
                 ON CONFLICT(id) DO UPDATE SET
                   title=excluded.title, kind=excluded.kind, start_date=excluded.start_date,
                   end_date=excluded.end_date, tzid=excluded.tzid, hour=excluded.hour,
                   rrule=excluded.rrule, exdates_json=excluded.exdates_json,
                   rdates_json=excluded.rdates_json, completed=excluded.completed,
                   notes=excluded.notes, meta_json=excluded.meta_json",
                params![
                    rec.id,
                    rec.title,
                    rec.kind,
                    start_s,
                    end_s,
                    rec.tzid,
                    rec.hour as i64,
                    rec.rrule,
                    ex_json,
                    r_json,
                    if rec.completed { 1 } else { 0 },
                    rec.notes,
                    meta_json,
                ],
            )
            .map_err(|e| ChronoError(e.to_string()))?;
        Ok(())
    }

    pub fn list_records(&self) -> Result<Vec<ChronoRecord>, ChronoError> {
        let mut stmt = self
            .conn
            .prepare(
                "SELECT id, title, kind, start_date, end_date, tzid, hour, rrule, exdates_json, rdates_json, completed, notes, meta_json
                 FROM records ORDER BY start_date ASC, id ASC",
            )
            .map_err(|e| ChronoError(e.to_string()))?;
        let rows = stmt
            .query_map([], |row| {
                let start_s: String = row.get(3)?;
                let end_s: Option<String> = row.get(4)?;
                let hour_i: i64 = row.get(6)?;
                let ex_json: String = row.get(8)?;
                let r_json: String = row.get(9)?;
                let comp_i: i64 = row.get(10)?;
                let meta_s: String = row.get(12)?;
                Ok(ChronoRecord {
                    id: row.get(0)?,
                    title: row.get(1)?,
                    kind: row.get(2)?,
                    start_date: parse_compact_date(&start_s).unwrap_or(CivilDate::new(2026, 1, 1)),
                    end_date: end_s.and_then(|s| parse_compact_date(&s).ok()),
                    tzid: row.get(5)?,
                    hour: hour_i.clamp(0, 23) as u8,
                    rrule: row.get(7)?,
                    exdates: serde_json::from_str(&ex_json).unwrap_or_default(),
                    rdates: serde_json::from_str(&r_json).unwrap_or_default(),
                    completed: comp_i != 0,
                    notes: row.get(11)?,
                    meta: serde_json::from_str(&meta_s).unwrap_or(serde_json::Value::Null),
                })
            })
            .map_err(|e| ChronoError(e.to_string()))?;
        let mut out = Vec::new();
        for r in rows {
            out.push(r.map_err(|e| ChronoError(e.to_string()))?);
        }
        Ok(out)
    }

    pub fn replace_records(&self, records: &[ChronoRecord]) -> Result<(), ChronoError> {
        self.conn
            .execute("DELETE FROM records", [])
            .map_err(|e| ChronoError(e.to_string()))?;
        for rec in records {
            self.upsert_record(rec)?;
        }
        Ok(())
    }

    pub fn set_pref(&self, key: &str, value: &str) -> Result<(), ChronoError> {
        self.conn
            .execute(
                "INSERT INTO preferences (key, value) VALUES (?1, ?2)
                 ON CONFLICT(key) DO UPDATE SET value=excluded.value",
                params![key, value],
            )
            .map_err(|e| ChronoError(e.to_string()))?;
        Ok(())
    }

    pub fn get_pref(&self, key: &str) -> Result<Option<String>, ChronoError> {
        let mut stmt = self
            .conn
            .prepare("SELECT value FROM preferences WHERE key = ?1")
            .map_err(|e| ChronoError(e.to_string()))?;
        let mut rows = stmt
            .query(params![key])
            .map_err(|e| ChronoError(e.to_string()))?;
        if let Some(row) = rows.next().map_err(|e| ChronoError(e.to_string()))? {
            let val: String = row.get(0).map_err(|e| ChronoError(e.to_string()))?;
            Ok(Some(val))
        } else {
            Ok(None)
        }
    }

    pub fn list_prefs(&self) -> Result<BTreeMap<String, String>, ChronoError> {
        let mut stmt = self
            .conn
            .prepare("SELECT key, value FROM preferences ORDER BY key ASC")
            .map_err(|e| ChronoError(e.to_string()))?;
        let rows = stmt
            .query_map([], |row| Ok((row.get::<_, String>(0)?, row.get::<_, String>(1)?)))
            .map_err(|e| ChronoError(e.to_string()))?;
        let mut out = BTreeMap::new();
        for row in rows {
            let (k, v) = row.map_err(|e| ChronoError(e.to_string()))?;
            out.insert(k, v);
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
                hour: 9,
                rrule: ev.rrule,
                exdates: ev.exdates,
                rdates: vec![],
                completed: false,
                notes: ev.description.unwrap_or_default(),
                meta: serde_json::Value::Null,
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
