//! Version-, source-, and live-freshness-aware Persistent Project Memory store.

use crate::store::{IndexStore, StoreError};
use crate::walker::sha256_hex;
use rusqlite::params;
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::fs;
use std::path::Path;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct MemoryEntry {
    pub id: i64,
    pub category: String,
    pub key: String,
    pub content: String,
    pub source_refs: Vec<String>,
    pub freshness: String, // "fresh" | "stale" | "missing"
    pub stale_refs: Vec<String>,
    pub updated_at: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PutMemoryRequest {
    pub category: String,
    pub key: String,
    pub content: String,
    #[serde(default)]
    pub source_refs: Vec<String>,
}

fn verify_live_freshness(
    workspace_root: &Path,
    stored_freshness: &str,
    refs: &[String],
    hashes_json: &str,
) -> (String, Vec<String>) {
    let stored_hashes: HashMap<String, String> =
        serde_json::from_str(hashes_json).unwrap_or_default();
    let mut stale_refs = Vec::new();
    let mut any_missing = false;

    for rel in refs {
        let abs = workspace_root.join(rel);
        match fs::read(&abs) {
            Ok(bytes) => {
                let live = sha256_hex(&bytes);
                if stored_hashes.get(rel).is_some_and(|h| *h != live) || !stored_hashes.contains_key(rel) {
                    stale_refs.push(rel.clone());
                }
            }
            Err(_) => {
                any_missing = true;
                stale_refs.push(rel.clone());
            }
        }
    }

    let eff_freshness = if any_missing && stale_refs.len() == refs.len() && !refs.is_empty() {
        "missing"
    } else if !stale_refs.is_empty() || stored_freshness != "fresh" {
        "stale"
    } else {
        "fresh"
    };
    (eff_freshness.to_string(), stale_refs)
}

impl IndexStore {
    /// List memory entries optionally filtered by category, verifying live disk SHA-256 freshness.
    pub fn list_memories(
        &self,
        workspace_root: &Path,
        category: Option<&str>,
        include_stale: bool,
    ) -> Result<Vec<MemoryEntry>, StoreError> {
        let sql = if category.is_some() {
            "SELECT id, category, mem_key, content, source_refs_json, source_hashes_json, freshness, updated_at
             FROM memory_entries WHERE category = ?1 ORDER BY updated_at DESC, id DESC"
        } else {
            "SELECT id, category, mem_key, content, source_refs_json, source_hashes_json, freshness, updated_at
             FROM memory_entries ORDER BY updated_at DESC, id DESC"
        };

        let mut stmt = self.conn().prepare(sql)?;
        let mapper = |r: &rusqlite::Row<'_>| {
            Ok((
                r.get::<_, i64>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, String>(2)?,
                r.get::<_, String>(3)?,
                r.get::<_, String>(4)?,
                r.get::<_, String>(5)?,
                r.get::<_, String>(6)?,
                r.get::<_, String>(7)?,
            ))
        };

        let rows = if let Some(cat) = category {
            stmt.query_map([cat], mapper)?
        } else {
            stmt.query_map([], mapper)?
        };

        let mut out = Vec::new();
        for row in rows {
            let (id, cat, key, content, refs_json, hashes_json, stored_freshness, updated_at) = row?;
            let refs: Vec<String> = serde_json::from_str(&refs_json).unwrap_or_default();
            let (freshness, stale_refs) =
                verify_live_freshness(workspace_root, &stored_freshness, &refs, &hashes_json);
            if !include_stale && freshness != "fresh" {
                continue;
            }
            out.push(MemoryEntry {
                id,
                category: cat,
                key,
                content,
                source_refs: refs,
                freshness,
                stale_refs,
                updated_at,
            });
        }
        Ok(out)
    }

    /// Retrieve a single memory entry by key with live freshness check.
    pub fn get_memory(&self, workspace_root: &Path, key: &str) -> Result<Option<MemoryEntry>, StoreError> {
        let all = self.list_memories(workspace_root, None, true)?;
        Ok(all.into_iter().find(|m| m.key == key))
    }

    /// Delete a memory entry by key. Returns true if a row was removed.
    pub fn delete_memory(&self, key: &str) -> Result<bool, StoreError> {
        let affected = self
            .conn()
            .execute("DELETE FROM memory_entries WHERE mem_key = ?1", params![key])?;
        Ok(affected > 0)
    }
}
