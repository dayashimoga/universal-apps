//! SQLite + FTS5 persistent repository knowledge store and incremental invalidator.

use crate::parser::parse_source;
use crate::semantic::{extract_semantic_features, rebuild_idf_in_tx};
use crate::walker::{sha256_hex, walk_workspace};
use rusqlite::{params, Connection};
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::Instant;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum StoreError {
    #[error("sqlite error: {0}")]
    Sqlite(#[from] rusqlite::Error),
    #[error("io error: {0}")]
    Io(#[from] std::io::Error),
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct IndexStats {
    pub files_scanned: usize,
    pub files_indexed: usize,
    pub files_skipped_unchanged: usize,
    pub files_removed: usize,
    pub symbols_total: usize,
    pub edges_total: usize,
    pub stale_memories_marked: usize,
    pub git_head: Option<String>,
    pub duration_ms: u128,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct IndexStatusReport {
    pub db_path: String,
    pub files_total: usize,
    pub symbols_total: usize,
    pub edges_total: usize,
    pub stale_files: Vec<String>,
    pub stale_memories: usize,
    pub git_head: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct SymbolMatch {
    pub rel_path: String,
    pub name: String,
    pub kind: String,
    pub signature: String,
    pub start_line: u32,
    pub end_line: u32,
}

pub struct IndexStore {
    conn: Connection,
    db_path: PathBuf,
}

impl IndexStore {
    /// Open or initialize `.tokenpilot/index.db` inside `workspace_root` (or explicit `db_path`).
    pub fn open(db_path: PathBuf) -> Result<Self, StoreError> {
        if let Some(parent) = db_path.parent() {
            fs::create_dir_all(parent)?;
        }
        let conn = Connection::open(&db_path)?;
        conn.execute_batch(
            "
            PRAGMA journal_mode = WAL;
            PRAGMA foreign_keys = ON;
            CREATE TABLE IF NOT EXISTS files (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                rel_path TEXT NOT NULL UNIQUE,
                language TEXT NOT NULL,
                sha256 TEXT NOT NULL,
                size_bytes INTEGER NOT NULL,
                is_test INTEGER NOT NULL DEFAULT 0,
                indexed_commit TEXT,
                stale INTEGER NOT NULL DEFAULT 0
            );
            CREATE TABLE IF NOT EXISTS symbols (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,
                name TEXT NOT NULL,
                kind TEXT NOT NULL,
                signature TEXT NOT NULL,
                start_line INTEGER NOT NULL,
                end_line INTEGER NOT NULL
            );
            CREATE TABLE IF NOT EXISTS edges (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,
                edge_kind TEXT NOT NULL,
                target TEXT NOT NULL,
                line INTEGER NOT NULL
            );
            CREATE VIRTUAL TABLE IF NOT EXISTS symbols_fts USING fts5(
                symbol_id UNINDEXED,
                name,
                signature,
                rel_path,
                kind
            );
            CREATE TABLE IF NOT EXISTS memory_entries (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                category TEXT NOT NULL,
                mem_key TEXT NOT NULL UNIQUE,
                content TEXT NOT NULL,
                source_refs_json TEXT NOT NULL,
                source_hashes_json TEXT NOT NULL,
                freshness TEXT NOT NULL DEFAULT 'fresh',
                updated_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS meta (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS prompt_audit (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                mode TEXT NOT NULL,
                model TEXT NOT NULL,
                orig_tokens INTEGER NOT NULL,
                opt_tokens INTEGER NOT NULL,
                saved_tokens INTEGER NOT NULL,
                savings_pct REAL NOT NULL,
                retention_score REAL NOT NULL,
                fallback_applied INTEGER NOT NULL DEFAULT 0,
                warnings_json TEXT NOT NULL,
                approved INTEGER NOT NULL DEFAULT 0,
                orig_prompt TEXT NOT NULL,
                opt_prompt TEXT NOT NULL,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS usage_events (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                task_id TEXT NOT NULL,
                model TEXT NOT NULL,
                measurement_type TEXT NOT NULL,
                orig_tokens INTEGER NOT NULL DEFAULT 0,
                opt_tokens INTEGER NOT NULL DEFAULT 0,
                saved_tokens INTEGER NOT NULL DEFAULT 0,
                avoided_context_tokens INTEGER NOT NULL DEFAULT 0,
                provider_input_tokens INTEGER NOT NULL DEFAULT 0,
                provider_output_tokens INTEGER NOT NULL DEFAULT 0,
                cost_usd REAL NOT NULL DEFAULT 0.0,
                created_at TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS privacy_settings (
                id INTEGER PRIMARY KEY CHECK (id = 1),
                local_only INTEGER NOT NULL DEFAULT 1,
                daily_token_budget INTEGER NOT NULL DEFAULT 100000,
                allow_external_upload INTEGER NOT NULL DEFAULT 0
            );
            CREATE TABLE IF NOT EXISTS semantic_vectors (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                file_id INTEGER NOT NULL REFERENCES files(id) ON DELETE CASCADE,
                rel_path TEXT NOT NULL,
                symbol_name TEXT NOT NULL,
                start_line INTEGER NOT NULL,
                end_line INTEGER NOT NULL,
                tf_json TEXT NOT NULL
            );
            CREATE TABLE IF NOT EXISTS semantic_idf (
                term TEXT PRIMARY KEY,
                idf REAL NOT NULL
            );
            ",
        )?;
        Ok(Self { conn, db_path })
    }

    pub fn default_db_path(workspace_root: &Path) -> PathBuf {
        workspace_root.join(".tokenpilot").join("index.db")
    }

    pub(crate) fn conn(&self) -> &Connection {
        &self.conn
    }

    fn current_git_head(workspace_root: &Path) -> Option<String> {
        let out = Command::new("git")
            .args(["rev-parse", "HEAD"])
            .current_dir(workspace_root)
            .output()
            .ok()?;
        if out.status.success() {
            let s = String::from_utf8_lossy(&out.stdout).trim().to_string();
            if !s.is_empty() {
                return Some(s);
            }
        }
        None
    }

    /// Incrementally index `workspace_root`, skipping unchanged SHA-256 files and marking stale memory.
    pub fn index_workspace(&mut self, workspace_root: &Path) -> Result<IndexStats, StoreError> {
        let started = Instant::now();
        let discovered = walk_workspace(workspace_root)?;
        let git_head = Self::current_git_head(workspace_root);

        let mut existing: HashMap<String, (i64, String)> = HashMap::new();
        {
            let mut stmt = self.conn.prepare("SELECT id, rel_path, sha256 FROM files")?;
            let rows = stmt.query_map([], |row| {
                Ok((row.get::<_, i64>(0)?, row.get::<_, String>(1)?, row.get::<_, String>(2)?))
            })?;
            for row in rows {
                let (id, rel, hash) = row?;
                existing.insert(rel, (id, hash));
            }
        }

        let live_paths: HashSet<String> = discovered.iter().map(|f| f.rel_path.clone()).collect();
        let mut changed_paths: HashSet<String> = HashSet::new();
        let mut files_removed = 0usize;
        let mut files_indexed = 0usize;
        let mut files_skipped = 0usize;

        let tx = self.conn.transaction()?;
        for (rel, (id, _)) in &existing {
            if !live_paths.contains(rel) {
                tx.execute("DELETE FROM symbols_fts WHERE rel_path = ?1", params![rel])?;
                tx.execute("DELETE FROM files WHERE id = ?1", params![id])?;
                changed_paths.insert(rel.clone());
                files_removed += 1;
            }
        }

        for file in &discovered {
            if let Some((_id, old_hash)) = existing.get(&file.rel_path) {
                if old_hash == &file.sha256 {
                    files_skipped += 1;
                    continue;
                }
                tx.execute("DELETE FROM symbols_fts WHERE rel_path = ?1", params![file.rel_path])?;
                tx.execute("DELETE FROM files WHERE rel_path = ?1", params![file.rel_path])?;
            }

            tx.execute(
                "INSERT INTO files (rel_path, language, sha256, size_bytes, is_test, indexed_commit, stale)
                 VALUES (?1, ?2, ?3, ?4, ?5, ?6, 0)",
                params![
                    file.rel_path,
                    file.language.as_str(),
                    file.sha256,
                    file.size_bytes as i64,
                    if file.is_test_file { 1 } else { 0 },
                    git_head
                ],
            )?;
            let file_id = tx.last_insert_rowid();
            let parsed = parse_source(&file.language, &file.content);
            let lines_cache: Vec<&str> = file.content.lines().collect();

            if parsed.symbols.is_empty() {
                let preview: String = lines_cache.iter().take(60).copied().collect::<Vec<_>>().join("\n");
                let tf = extract_semantic_features(&format!("{} {}", file.rel_path, preview));
                if let Ok(tf_json) = serde_json::to_string(&tf) {
                    tx.execute(
                        "INSERT INTO semantic_vectors (file_id, rel_path, symbol_name, start_line, end_line, tf_json)
                         VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
                        params![file_id, file.rel_path, file.rel_path, 1u32, (lines_cache.len() as u32).max(1), tf_json],
                    )?;
                }
            }

            for sym in &parsed.symbols {
                tx.execute(
                    "INSERT INTO symbols (file_id, name, kind, signature, start_line, end_line)
                     VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
                    params![file_id, sym.name, sym.kind, sym.signature, sym.start_line, sym.end_line],
                )?;
                let sym_id = tx.last_insert_rowid();
                tx.execute(
                    "INSERT INTO symbols_fts (symbol_id, name, signature, rel_path, kind) VALUES (?1, ?2, ?3, ?4, ?5)",
                    params![sym_id, sym.name, sym.signature, file.rel_path, sym.kind],
                )?;
                let s_idx = sym.start_line.saturating_sub(1) as usize;
                let e_idx = (sym.end_line as usize).min(lines_cache.len());
                let body = if s_idx < e_idx {
                    lines_cache[s_idx..e_idx].join("\n")
                } else {
                    sym.signature.clone()
                };
                let tf = extract_semantic_features(&format!("{} {} {} {}", file.rel_path, sym.name, sym.signature, body));
                if let Ok(tf_json) = serde_json::to_string(&tf) {
                    tx.execute(
                        "INSERT INTO semantic_vectors (file_id, rel_path, symbol_name, start_line, end_line, tf_json)
                         VALUES (?1, ?2, ?3, ?4, ?5, ?6)",
                        params![file_id, file.rel_path, sym.name, sym.start_line, sym.end_line, tf_json],
                    )?;
                }
            }

            for edge in &parsed.edges {
                tx.execute(
                    "INSERT INTO edges (file_id, edge_kind, target, line) VALUES (?1, ?2, ?3, ?4)",
                    params![file_id, edge.edge_kind, edge.target, edge.line],
                )?;
            }

            changed_paths.insert(file.rel_path.clone());
            files_indexed += 1;
        }

        let stale_memories_marked = Self::invalidate_stale_memories(&tx, &changed_paths)?;
        if files_indexed > 0 || files_removed > 0 {
            rebuild_idf_in_tx(&tx)?;
        }
        if let Some(ref head) = git_head {
            tx.execute(
                "INSERT INTO meta (key, value) VALUES ('git_head', ?1)
                 ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                params![head],
            )?;
        }
        tx.commit()?;

        let symbols_total: usize = self
            .conn
            .query_row("SELECT COUNT(*) FROM symbols", [], |r| r.get::<_, i64>(0))? as usize;
        let edges_total: usize = self
            .conn
            .query_row("SELECT COUNT(*) FROM edges", [], |r| r.get::<_, i64>(0))? as usize;

        Ok(IndexStats {
            files_scanned: discovered.len(),
            files_indexed,
            files_skipped_unchanged: files_skipped,
            files_removed,
            symbols_total,
            edges_total,
            stale_memories_marked,
            git_head,
            duration_ms: started.elapsed().as_millis(),
        })
    }

    fn invalidate_stale_memories(
        tx: &rusqlite::Transaction<'_>,
        changed_paths: &HashSet<String>,
    ) -> Result<usize, rusqlite::Error> {
        if changed_paths.is_empty() {
            return Ok(0);
        }
        let mut stmt = tx.prepare(
            "SELECT id, source_refs_json FROM memory_entries WHERE freshness = 'fresh'",
        )?;
        let rows = stmt.query_map([], |r| Ok((r.get::<_, i64>(0)?, r.get::<_, String>(1)?)))?;
        let mut to_mark = Vec::new();
        for row in rows {
            let (id, refs_json) = row?;
            let refs: Vec<String> = serde_json::from_str(&refs_json).unwrap_or_default();
            if refs.iter().any(|p| changed_paths.contains(p)) {
                to_mark.push(id);
            }
        }
        drop(stmt);
        let count = to_mark.len();
        for id in to_mark {
            tx.execute(
                "UPDATE memory_entries SET freshness = 'stale' WHERE id = ?1",
                params![id],
            )?;
        }
        Ok(count)
    }

    /// Record a source-traceable memory entry with live SHA-256 hashes.
    pub fn put_memory(
        &self,
        workspace_root: &Path,
        category: &str,
        key: &str,
        content: &str,
        source_refs: &[String],
    ) -> Result<(), StoreError> {
        let mut hashes: HashMap<String, String> = HashMap::new();
        for rel in source_refs {
            let abs = workspace_root.join(rel);
            if let Ok(bytes) = fs::read(abs) {
                hashes.insert(rel.clone(), sha256_hex(&bytes));
            }
        }
        let refs_json = serde_json::to_string(source_refs).unwrap_or_else(|_| "[]".to_string());
        let hashes_json = serde_json::to_string(&hashes).unwrap_or_else(|_| "{}".to_string());
        self.conn.execute(
            "INSERT INTO memory_entries (category, mem_key, content, source_refs_json, source_hashes_json, freshness, updated_at)
             VALUES (?1, ?2, ?3, ?4, ?5, 'fresh', datetime('now'))
             ON CONFLICT(mem_key) DO UPDATE SET
               category = excluded.category,
               content = excluded.content,
               source_refs_json = excluded.source_refs_json,
               source_hashes_json = excluded.source_hashes_json,
               freshness = 'fresh',
               updated_at = datetime('now')",
            params![category, key, content, refs_json, hashes_json],
        )?;
        Ok(())
    }

    /// Inspect live disk hashes vs. indexed state without trusting stale summaries.
    pub fn index_status(&self, workspace_root: &Path) -> Result<IndexStatusReport, StoreError> {
        let files_total: usize = self
            .conn
            .query_row("SELECT COUNT(*) FROM files", [], |r| r.get::<_, i64>(0))? as usize;
        let symbols_total: usize = self
            .conn
            .query_row("SELECT COUNT(*) FROM symbols", [], |r| r.get::<_, i64>(0))? as usize;
        let edges_total: usize = self
            .conn
            .query_row("SELECT COUNT(*) FROM edges", [], |r| r.get::<_, i64>(0))? as usize;
        let stale_memories: usize = self.conn.query_row(
            "SELECT COUNT(*) FROM memory_entries WHERE freshness != 'fresh'",
            [],
            |r| r.get::<_, i64>(0),
        )? as usize;

        let mut stale_files = Vec::new();
        let mut stmt = self.conn.prepare("SELECT rel_path, sha256 FROM files ORDER BY rel_path")?;
        let rows = stmt.query_map([], |r| Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?)))?;
        for row in rows {
            let (rel, stored_hash) = row?;
            let abs = workspace_root.join(&rel);
            let is_stale = match fs::read(abs) {
                Ok(bytes) => sha256_hex(&bytes) != stored_hash,
                Err(_) => true,
            };
            if is_stale {
                stale_files.push(rel);
            }
        }

        let git_head: Option<String> = self
            .conn
            .query_row("SELECT value FROM meta WHERE key = 'git_head'", [], |r| r.get(0))
            .ok();

        Ok(IndexStatusReport {
            db_path: self.db_path.to_string_lossy().into_owned(),
            files_total,
            symbols_total,
            edges_total,
            stale_files,
            stale_memories,
            git_head,
        })
    }

    /// Query indexed symbols via SQLite FTS5 BM25 ranking.
    pub fn search_fts(&self, query: &str, limit: usize) -> Result<Vec<SymbolMatch>, StoreError> {
        let sanitized: Vec<String> = query
            .split_whitespace()
            .map(|t| t.chars().filter(|c| c.is_alphanumeric() || *c == '_').collect::<String>())
            .filter(|t| !t.is_empty())
            .map(|t| format!("{t}*"))
            .collect();
        if sanitized.is_empty() {
            return Ok(Vec::new());
        }
        let fts_query = sanitized.join(" ");
        let mut stmt = self.conn.prepare(
            "SELECT s.name, s.kind, s.signature, f.rel_path, s.start_line, s.end_line
             FROM symbols_fts fts
             JOIN symbols s ON s.id = CAST(fts.symbol_id AS INTEGER)
             JOIN files f ON f.id = s.file_id
             WHERE symbols_fts MATCH ?1
             ORDER BY bm25(symbols_fts)
             LIMIT ?2",
        )?;
        let rows = stmt.query_map(params![fts_query, limit as i64], |r| {
            Ok(SymbolMatch {
                name: r.get(0)?,
                kind: r.get(1)?,
                signature: r.get(2)?,
                rel_path: r.get(3)?,
                start_line: r.get(4)?,
                end_line: r.get(5)?,
            })
        })?;
        let mut out = Vec::new();
        for r in rows {
            out.push(r?);
        }
        Ok(out)
    }
}
