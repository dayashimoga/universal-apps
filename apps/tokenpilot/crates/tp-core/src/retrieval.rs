//! Task-aware hybrid context retrieval, deduplication, and anti-stale live source verification.

use crate::store::{IndexStore, StoreError};
use crate::walker::sha256_hex;
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::fs;
use std::path::Path;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ContextRequest {
    pub query: String,
    #[serde(default = "default_budget")]
    pub token_budget: usize,
    #[serde(default = "default_max_items")]
    pub max_items: usize,
    #[serde(default = "default_true")]
    pub include_neighbors: bool,
}

fn default_budget() -> usize {
    2000
}
fn default_max_items() -> usize {
    12
}
fn default_true() -> bool {
    true
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ContextChunk {
    pub rel_path: String,
    pub symbol_name: String,
    pub start_line: u32,
    pub end_line: u32,
    pub snippet: String,
    pub score: f64,
    pub source_kind: String, // "exact_symbol" | "fts5" | "graph_neighbor"
    pub freshness: String,   // "fresh" | "stale_reloaded_live" | "missing_on_disk"
    pub estimated_tokens: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ContextPack {
    pub query: String,
    pub token_budget: usize,
    pub total_estimated_tokens: usize,
    pub raw_workspace_tokens_estimate: usize,
    pub reduction_vs_raw_pct: f64,
    pub semantic_matches_count: usize,
    pub deduplicated_count: usize,
    pub stale_files_reloaded: Vec<String>,
    pub chunks: Vec<ContextChunk>,
}

fn estimate_tokens_heuristic(text: &str) -> usize {
    text.len().div_ceil(4).max(1)
}

fn slice_lines(content: &str, start_line: u32, end_line: u32) -> String {
    let lines: Vec<&str> = content.lines().collect();
    if lines.is_empty() {
        return String::new();
    }
    let start_idx = start_line.saturating_sub(1) as usize;
    let end_idx = (end_line as usize).min(lines.len());
    if start_idx >= lines.len() || start_idx >= end_idx {
        return lines.iter().take(40).copied().collect::<Vec<_>>().join("\n");
    }
    lines[start_idx..end_idx].join("\n")
}

impl IndexStore {
    /// Build a deduplicated, budget-capped context pack verifying live file freshness on disk.
    pub fn build_context_pack(
        &self,
        workspace_root: &Path,
        req: &ContextRequest,
    ) -> Result<ContextPack, StoreError> {
        let terms: Vec<String> = req
            .query
            .split_whitespace()
            .map(|t| t.chars().filter(|c| c.is_alphanumeric() || *c == '_').collect::<String>())
            .filter(|t| !t.is_empty())
            .collect();

        if terms.is_empty() {
            return Ok(ContextPack {
                query: req.query.clone(),
                token_budget: req.token_budget,
                total_estimated_tokens: 0,
                raw_workspace_tokens_estimate: 0,
                reduction_vs_raw_pct: 0.0,
                semantic_matches_count: 0,
                deduplicated_count: 0,
                stale_files_reloaded: Vec::new(),
                chunks: Vec::new(),
            });
        }

        // Candidate tuple: (rel_path, symbol_name, start_line, end_line, score, source_kind, stored_hash)
        type Candidate = (String, String, u32, u32, f64, String, String);
        let mut candidates: Vec<Candidate> = Vec::new();

        // 1. Exact / case-insensitive symbol name match
        {
            let mut stmt = self.conn().prepare(
                "SELECT f.rel_path, s.name, s.start_line, s.end_line, f.sha256
                 FROM symbols s
                 JOIN files f ON f.id = s.file_id
                 WHERE LOWER(s.name) = LOWER(?1)",
            )?;
            for term in &terms {
                let rows = stmt.query_map([term], |r| {
                    Ok((
                        r.get::<_, String>(0)?,
                        r.get::<_, String>(1)?,
                        r.get::<_, u32>(2)?,
                        r.get::<_, u32>(3)?,
                        r.get::<_, String>(4)?,
                    ))
                })?;
                for row in rows {
                    let (rel, name, sl, el, hash) = row?;
                    candidates.push((rel, name, sl, el, 100.0, "exact_symbol".to_string(), hash));
                }
            }
        }

        // 2. FTS5 BM25 symbol + path search
        for (idx, m) in self.search_fts(&req.query, req.max_items * 2)?.into_iter().enumerate() {
            let hash: String = self
                .conn()
                .query_row(
                    "SELECT sha256 FROM files WHERE rel_path = ?1",
                    [&m.rel_path],
                    |r| r.get(0),
                )
                .unwrap_or_default();
            let score = 70.0 - (idx as f64 * 2.0).min(40.0);
            candidates.push((m.rel_path, m.name, m.start_line, m.end_line, score, "fts5".to_string(), hash));
        }

        // 2b. Local semantic TF-IDF sparse vector retrieval
        let semantic_hits = self.search_semantic(&req.query, req.max_items * 2)?;
        let semantic_matches_count = semantic_hits.len();
        for m in semantic_hits {
            let hash: String = self
                .conn()
                .query_row(
                    "SELECT sha256 FROM files WHERE rel_path = ?1",
                    [&m.rel_path],
                    |r| r.get(0),
                )
                .unwrap_or_default();
            let score = (m.similarity * 68.0).max(12.0);
            candidates.push((
                m.rel_path,
                m.symbol_name,
                m.start_line,
                m.end_line,
                score,
                "semantic_vector".to_string(),
                hash,
            ));
        }

        // Compute file dependency centrality bonus (degree across edges)
        let mut degree_map: HashMap<String, usize> = HashMap::new();
        if let Ok(mut estmt) = self.conn().prepare(
            "SELECT f.rel_path, e.target FROM edges e JOIN files f ON f.id = e.file_id",
        ) {
            if let Ok(erows) = estmt.query_map([], |r| Ok((r.get::<_, String>(0)?, r.get::<_, String>(1)?))) {
                for row in erows.flatten() {
                    *degree_map.entry(row.0).or_insert(0) += 1;
                    *degree_map.entry(row.1).or_insert(0) += 1;
                }
            }
        }
        for c in &mut candidates {
            let deg = degree_map.get(&c.0).copied().unwrap_or(0);
            c.4 += (deg as f64 * 2.5).min(15.0);
        }

        // 3. Optional 1-hop graph neighbor expansion around top candidate files
        candidates.sort_by(|a, b| b.4.partial_cmp(&a.4).unwrap_or(std::cmp::Ordering::Equal));
        if req.include_neighbors && !candidates.is_empty() {
            let seed_files: Vec<String> = candidates
                .iter()
                .take(3)
                .map(|c| c.0.clone())
                .collect::<HashSet<_>>()
                .into_iter()
                .collect();
            for seed in seed_files {
                if let Ok(sub) = self.subgraph_neighbors(&seed, 1) {
                    for node in sub.nodes {
                        if let Some(rel) = node.rel_path {
                            if rel == seed {
                                continue;
                            }
                            let hash: String = self
                                .conn()
                                .query_row(
                                    "SELECT sha256 FROM files WHERE rel_path = ?1",
                                    [&rel],
                                    |r| r.get(0),
                                )
                                .unwrap_or_default();
                            candidates.push((
                                rel,
                                node.label,
                                node.line.unwrap_or(1),
                                node.line.unwrap_or(1) + 20,
                                30.0,
                                "graph_neighbor".to_string(),
                                hash,
                            ));
                        }
                    }
                }
            }
        }

        candidates.sort_by(|a, b| b.4.partial_cmp(&a.4).unwrap_or(std::cmp::Ordering::Equal));

        // 4. Deduplicate & enforce live-disk anti-stale check + token budget
        let mut seen_ranges: HashMap<String, Vec<(u32, u32)>> = HashMap::new();
        let mut deduplicated_count = 0usize;
        let mut stale_set: HashSet<String> = HashSet::new();
        let mut chunks: Vec<ContextChunk> = Vec::new();
        let mut used_tokens = 0usize;

        for (rel, sym_name, sl, el, score, src_kind, stored_hash) in candidates {
            if chunks.len() >= req.max_items {
                break;
            }
            let overlaps = seen_ranges
                .get(&rel)
                .is_some_and(|ranges| ranges.iter().any(|&(a, b)| sl <= b && el >= a));
            if overlaps {
                deduplicated_count += 1;
                continue;
            }

            let abs = workspace_root.join(&rel);
            let (snippet, freshness) = match fs::read(&abs) {
                Ok(bytes) => {
                    let live_hash = sha256_hex(&bytes);
                    let text = String::from_utf8_lossy(&bytes).into_owned();
                    if live_hash == stored_hash {
                        (slice_lines(&text, sl, el), "fresh".to_string())
                    } else {
                        stale_set.insert(rel.clone());
                        // Never trust stale offsets: reload live file slice from top/matching lines
                        let live_slice = slice_lines(&text, 1, 60);
                        (live_slice, "stale_reloaded_live".to_string())
                    }
                }
                Err(_) => {
                    stale_set.insert(rel.clone());
                    continue;
                }
            };

            let est = estimate_tokens_heuristic(&snippet);
            if used_tokens + est > req.token_budget && !chunks.is_empty() {
                continue;
            }
            used_tokens += est;
            seen_ranges.entry(rel.clone()).or_default().push((sl, el));
            chunks.push(ContextChunk {
                rel_path: rel,
                symbol_name: sym_name,
                start_line: sl,
                end_line: el,
                snippet,
                score,
                source_kind: src_kind,
                freshness,
                estimated_tokens: est,
            });
        }

        let mut stale_files_reloaded: Vec<String> = stale_set.into_iter().collect();
        stale_files_reloaded.sort();

        let total_workspace_bytes: i64 = self
            .conn()
            .query_row("SELECT COALESCE(SUM(size_bytes), 0) FROM files", [], |r| r.get(0))
            .unwrap_or(0);
        let raw_workspace_tokens_estimate = (total_workspace_bytes.max(0) as usize).div_ceil(4);
        let reduction_vs_raw_pct = if raw_workspace_tokens_estimate > used_tokens && raw_workspace_tokens_estimate > 0 {
            (((raw_workspace_tokens_estimate - used_tokens) as f64 / raw_workspace_tokens_estimate as f64) * 10_000.0).round() / 100.0
        } else {
            0.0
        };

        Ok(ContextPack {
            query: req.query.clone(),
            token_budget: req.token_budget,
            total_estimated_tokens: used_tokens,
            raw_workspace_tokens_estimate,
            reduction_vs_raw_pct,
            semantic_matches_count,
            deduplicated_count,
            stale_files_reloaded,
            chunks,
        })
    }
}
