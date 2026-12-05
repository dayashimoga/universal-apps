//! Deterministic local semantic index using identifier splitting + character n-gram TF-IDF sparse vectors.

use crate::store::{IndexStore, StoreError};
use rusqlite::params;
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};

const MAX_TERMS_PER_DOC: usize = 64;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct SemanticMatch {
    pub rel_path: String,
    pub symbol_name: String,
    pub start_line: u32,
    pub end_line: u32,
    pub similarity: f64,
}

/// Extract normalized word stems, identifier sub-tokens, and char 3-grams from source/query text.
pub fn extract_semantic_features(text: &str) -> HashMap<String, f64> {
    let mut raw_words: Vec<String> = Vec::new();
    let mut current = String::new();

    for ch in text.chars() {
        if ch.is_alphanumeric() {
            if ch.is_uppercase() && !current.is_empty() && current.chars().last().is_some_and(|p| p.is_lowercase()) {
                raw_words.push(current.to_lowercase());
                current.clear();
            }
            current.push(ch);
        } else if !current.is_empty() {
            raw_words.push(current.to_lowercase());
            current.clear();
        }
    }
    if !current.is_empty() {
        raw_words.push(current.to_lowercase());
    }

    let mut counts: HashMap<String, f64> = HashMap::new();
    for word in &raw_words {
        if word.len() < 2 {
            continue;
        }
        *counts.entry(format!("w:{word}")).or_insert(0.0) += 2.0;

        // Character 3-grams catch partial stems & morphological variations (validate/validation/valid)
        let chars: Vec<char> = word.chars().collect();
        if chars.len() >= 3 {
            for win in chars.windows(3) {
                let tri: String = win.iter().collect();
                *counts.entry(format!("c:{tri}")).or_insert(0.0) += 0.6;
            }
        }
    }

    // Keep top MAX_TERMS_PER_DOC normalized sublinear TF weights
    let mut entries: Vec<(String, f64)> = counts
        .into_iter()
        .map(|(k, c)| (k, 1.0 + c.ln()))
        .collect();
    entries.sort_by(|a, b| {
        b.1.partial_cmp(&a.1)
            .unwrap_or(std::cmp::Ordering::Equal)
            .then_with(|| a.0.cmp(&b.0))
    });
    entries.truncate(MAX_TERMS_PER_DOC);

    let norm = entries.iter().map(|(_, v)| v * v).sum::<f64>().sqrt();
    if norm <= f64::EPSILON {
        return HashMap::new();
    }
    entries.into_iter().map(|(k, v)| (k, v / norm)).collect()
}

pub fn tfidf_cosine_similarity(
    query_tf: &HashMap<String, f64>,
    doc_tf: &HashMap<String, f64>,
    idf_map: &HashMap<String, f64>,
) -> f64 {
    if query_tf.is_empty() || doc_tf.is_empty() {
        return 0.0;
    }
    let mut dot = 0.0;
    let mut q_sq = 0.0;
    let mut d_sq = 0.0;

    for (term, &qw) in query_tf {
        let idf = idf_map.get(term).copied().unwrap_or(1.0);
        let qv = qw * idf;
        q_sq += qv * qv;
        if let Some(&dw) = doc_tf.get(term) {
            dot += qv * (dw * idf);
        }
    }
    for (term, &dw) in doc_tf {
        let idf = idf_map.get(term).copied().unwrap_or(1.0);
        let dv = dw * idf;
        d_sq += dv * dv;
    }

    let denom = q_sq.sqrt() * d_sq.sqrt();
    if denom <= f64::EPSILON {
        0.0
    } else {
        (dot / denom).clamp(0.0, 1.0)
    }
}

pub(crate) fn rebuild_idf_in_tx(tx: &rusqlite::Transaction<'_>) -> Result<(), rusqlite::Error> {
    tx.execute("DELETE FROM semantic_idf", [])?;
    let mut df: HashMap<String, usize> = HashMap::new();
    let mut total_docs = 0usize;
    {
        let mut stmt = tx.prepare("SELECT tf_json FROM semantic_vectors")?;
        let rows = stmt.query_map([], |r| r.get::<_, String>(0))?;
        for row in rows {
            total_docs += 1;
            let tf: HashMap<String, f64> = serde_json::from_str(&row?).unwrap_or_default();
            let unique_terms: HashSet<String> = tf.into_keys().collect();
            for term in unique_terms {
                *df.entry(term).or_insert(0) += 1;
            }
        }
    }
    if total_docs == 0 {
        return Ok(());
    }
    let n = total_docs as f64;
    let mut ins = tx.prepare("INSERT INTO semantic_idf (term, idf) VALUES (?1, ?2)")?;
    for (term, count) in df {
        let idf = ((1.0 + n) / (1.0 + count as f64)).ln() + 1.0;
        ins.execute(params![term, idf])?;
    }
    Ok(())
}

impl IndexStore {
    /// Query indexed symbol & file segments by local sparse TF-IDF cosine similarity.
    pub fn search_semantic(&self, query: &str, limit: usize) -> Result<Vec<SemanticMatch>, StoreError> {
        let query_tf = extract_semantic_features(query);
        if query_tf.is_empty() || limit == 0 {
            return Ok(Vec::new());
        }

        let mut idf_map = HashMap::new();
        {
            let mut stmt = self.conn().prepare("SELECT term, idf FROM semantic_idf")?;
            let rows = stmt.query_map([], |r| Ok((r.get::<_, String>(0)?, r.get::<_, f64>(1)?)))?;
            for row in rows {
                let (t, v) = row?;
                idf_map.insert(t, v);
            }
        }

        let mut scored: Vec<SemanticMatch> = Vec::new();
        let mut stmt = self.conn().prepare(
            "SELECT rel_path, symbol_name, start_line, end_line, tf_json FROM semantic_vectors",
        )?;
        let rows = stmt.query_map([], |r| {
            Ok((
                r.get::<_, String>(0)?,
                r.get::<_, String>(1)?,
                r.get::<_, u32>(2)?,
                r.get::<_, u32>(3)?,
                r.get::<_, String>(4)?,
            ))
        })?;
        for row in rows {
            let (rel_path, symbol_name, start_line, end_line, tf_json) = row?;
            let doc_tf: HashMap<String, f64> = serde_json::from_str(&tf_json).unwrap_or_default();
            let sim = tfidf_cosine_similarity(&query_tf, &doc_tf, &idf_map);
            if sim > 0.05 {
                scored.push(SemanticMatch {
                    rel_path,
                    symbol_name,
                    start_line,
                    end_line,
                    similarity: (sim * 10_000.0).round() / 10_000.0,
                });
            }
        }
        scored.sort_by(|a, b| {
            b.similarity
                .partial_cmp(&a.similarity)
                .unwrap_or(std::cmp::Ordering::Equal)
                .then_with(|| a.rel_path.cmp(&b.rel_path))
        });
        scored.truncate(limit);
        Ok(scored)
    }
}
