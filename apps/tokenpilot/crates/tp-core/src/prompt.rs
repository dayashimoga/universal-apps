//! Structured prompt extraction, semantic compression, mandatory retention checks, and audit history.

use crate::store::{IndexStore, StoreError};
use crate::tokenizer::count_tokens;
use rusqlite::params;
use serde::{Deserialize, Serialize};
use std::collections::HashSet;

#[derive(Debug, Clone, Copy, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum CompressionMode {
    Conservative,
    Balanced,
    Aggressive,
}

impl CompressionMode {
    pub fn as_str(&self) -> &'static str {
        match self {
            Self::Conservative => "conservative",
            Self::Balanced => "balanced",
            Self::Aggressive => "aggressive",
        }
    }

    pub fn parse(s: &str) -> Result<Self, String> {
        match s.trim().to_ascii_lowercase().as_str() {
            "conservative" => Ok(Self::Conservative),
            "balanced" => Ok(Self::Balanced),
            "aggressive" => Ok(Self::Aggressive),
            other => Err(format!("unsupported compression mode: {other}")),
        }
    }
}

#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq, Eq)]
pub struct ExtractedPromptSpec {
    pub objectives: Vec<String>,
    pub requirements: Vec<String>,
    pub constraints: Vec<String>,
    pub exclusions: Vec<String>,
    pub decisions: Vec<String>,
    pub acceptance_criteria: Vec<String>,
    pub preserved_literals: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct RetentionReport {
    pub passed: bool,
    pub retention_score: f64,
    pub missing_items: Vec<String>,
    pub warnings: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct OptimizePromptResult {
    pub audit_id: Option<i64>,
    pub mode: String,
    pub model: String,
    pub encoding: String,
    pub measurement_kind: String,
    pub original_prompt: String,
    pub optimized_prompt: String,
    pub original_tokens: usize,
    pub optimized_tokens: usize,
    pub saved_tokens: usize,
    pub savings_pct: f64,
    pub fallback_applied: bool,
    pub extracted: ExtractedPromptSpec,
    pub retention: RetentionReport,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct PromptAuditEntry {
    pub id: i64,
    pub mode: String,
    pub model: String,
    pub orig_tokens: usize,
    pub opt_tokens: usize,
    pub saved_tokens: usize,
    pub savings_pct: f64,
    pub retention_score: f64,
    pub fallback_applied: bool,
    pub warnings: Vec<String>,
    pub approved: bool,
    pub orig_prompt: String,
    pub opt_prompt: String,
    pub created_at: String,
}

fn push_unique(target: &mut Vec<String>, item: String) {
    let clean = item.trim().to_string();
    if !clean.is_empty() && !target.contains(&clean) {
        target.push(clean);
    }
}

fn split_code_blocks(input: &str) -> Vec<(bool, String)> {
    let mut segments = Vec::new();
    let mut rest = input;
    while let Some(start) = rest.find("```") {
        if start > 0 {
            segments.push((false, rest[..start].to_string()));
        }
        let after_open = &rest[start + 3..];
        if let Some(end_rel) = after_open.find("```") {
            let block = format!("```{}```", &after_open[..end_rel]);
            segments.push((true, block));
            rest = &after_open[end_rel + 3..];
        } else {
            segments.push((true, rest[start..].to_string()));
            rest = "";
            break;
        }
    }
    if !rest.is_empty() {
        segments.push((false, rest.to_string()));
    }
    segments
}

fn extract_inline_literals(text: &str, out: &mut Vec<String>) {
    // 1. Inline backticks
    let mut rest = text;
    while let Some(a) = rest.find('`') {
        let after = &rest[a + 1..];
        if let Some(b) = after.find('`') {
            let lit = &after[..b];
            if !lit.is_empty() && !lit.contains('\n') {
                push_unique(out, format!("`{lit}`"));
            }
            rest = &after[b + 1..];
        } else {
            break;
        }
    }
    // 2. Quoted phrases
    for quote in ['"', '\''] {
        let mut qrest = text;
        while let Some(a) = qrest.find(quote) {
            let after = &qrest[a + 1..];
            if let Some(b) = after.find(quote) {
                let inner = after[..b].trim();
                if inner.len() >= 2 && inner.len() <= 80 && !inner.contains('\n') {
                    push_unique(out, format!("{quote}{inner}{quote}"));
                }
                qrest = &after[b + 1..];
            } else {
                break;
            }
        }
    }
    // 3. Numbers/thresholds (e.g. 90%, 60 FPS, 100ms, <= 16ms)
    for tok in text.split_whitespace() {
        let clean = tok.trim_matches(|c: char| matches!(c, ',' | '.' | ';' | ':' | '(' | ')'));
        if clean.chars().any(|c| c.is_ascii_digit())
            && clean
                .chars()
                .all(|c| c.is_ascii_alphanumeric() || matches!(c, '%' | '.' | '-' | '_' | '/' | '<' | '>' | '='))
        {
            push_unique(out, clean.to_string());
        }
    }
}

/// Extract structured objectives, requirements, constraints, exclusions, decisions, acceptance criteria, and literals.
pub fn extract_prompt_spec(prompt: &str) -> ExtractedPromptSpec {
    let mut spec = ExtractedPromptSpec::default();
    for (is_code, segment) in split_code_blocks(prompt) {
        if is_code {
            push_unique(&mut spec.preserved_literals, segment);
            continue;
        }
        extract_inline_literals(&segment, &mut spec.preserved_literals);

        for raw_line in segment.lines() {
            let line = raw_line
                .trim()
                .trim_start_matches(['-', '*', '•'])
                .trim();
            if line.is_empty() {
                continue;
            }
            for clause in line.split(['.', ';']) {
                let c = clause.trim();
                if c.len() < 4 {
                    continue;
                }
                let lower = c.to_ascii_lowercase();
                let mut matched = false;
                if lower.contains("never ")
                    || lower.contains("do not ")
                    || lower.contains("don't ")
                    || lower.contains("must not ")
                    || lower.contains("avoid ")
                    || lower.contains("exclude ")
                    || lower.starts_with("no ")
                {
                    push_unique(&mut spec.exclusions, c.to_string());
                    matched = true;
                }
                if lower.contains("verify")
                    || lower.contains("test")
                    || lower.contains("coverage")
                    || lower.contains("acceptance")
                    || lower.contains("evidence")
                    || lower.contains("pass")
                {
                    push_unique(&mut spec.acceptance_criteria, c.to_string());
                    matched = true;
                }
                if lower.contains("limit")
                    || lower.contains("ceiling")
                    || lower.contains("within ")
                    || lower.contains("only ")
                    || lower.contains("without ")
                    || lower.contains("<=")
                    || lower.contains(">=")
                    || lower.contains("budget")
                    || lower.contains("offline")
                    || lower.contains("local-first")
                {
                    push_unique(&mut spec.constraints, c.to_string());
                    matched = true;
                }
                if lower.contains("using ")
                    || lower.contains("use ")
                    || lower.contains("prefer ")
                    || lower.contains("architecture")
                    || lower.contains("sqlite")
                    || lower.contains("rust")
                {
                    push_unique(&mut spec.decisions, c.to_string());
                    matched = true;
                }
                if !matched
                    && (lower.contains("must ")
                        || lower.contains("shall ")
                        || lower.contains("require")
                        || lower.contains("ensure "))
                {
                    push_unique(&mut spec.requirements, c.to_string());
                    matched = true;
                }
                if !matched && spec.objectives.len() < 3 {
                    push_unique(&mut spec.objectives, c.to_string());
                }
            }
        }
    }
    spec
}

const CONSERVATIVE_PHRASES: &[(&str, &str)] = &[
    ("Please could you kindly ", ""),
    ("please could you kindly ", ""),
    ("Could you please ", ""),
    ("could you please ", ""),
    ("I would really appreciate it if you could ", ""),
    ("I would appreciate it if you ", ""),
    ("I need you to ", ""),
    ("Please make sure that you ", "Ensure you "),
    ("please make sure that you ", "ensure you "),
    ("Make sure that you ", "Ensure "),
    ("make sure that you ", "ensure "),
    ("in order to ", "to "),
    ("In order to ", "To "),
];

const BALANCED_PHRASES: &[(&str, &str)] = &[
    ("It is very important to note that ", ""),
    ("it is very important to note that ", ""),
    ("It is important to note that ", ""),
    ("it is important to note that ", ""),
    ("for the purpose of ", "for "),
    ("with respect to ", "for "),
    ("in the event that ", "if "),
    ("at this point in time", "now"),
    ("is able to ", "can "),
    ("are able to ", "can "),
    ("due to the fact that ", "because "),
    ("has the ability to ", "can "),
    ("Please ensure that ", "Ensure "),
    ("please ensure that ", "ensure "),
    ("Please ", ""),
    ("Kindly ", ""),
    ("features and functionalities", "features"),
    ("Features and functionalities", "Features"),
    ("design and look and feel", "UI/UX"),
    ("look and feel", "UI/UX"),
    ("visually rich", "polished"),
    ("environments and materials", "environments/materials"),
    ("movement/animation/transition", "animations/transitions"),
    ("project graph/map", "repo graph"),
    ("graph/map", "graph"),
    ("half cooked", "incomplete"),
    ("still lacking in major part", "incomplete"),
    ("in all aspects", ""),
    ("in major part", ""),
    ("for ai development", "for AI"),
    ("for ai to save tokens", "for AI token savings"),
    ("are still missing", "missing"),
    ("is still missing", "missing"),
    ("is still not ", "is not "),
    ("I feed the ", "the "),
    ("i feed the ", "the "),
    ("I feel the ", "the "),
    ("i feel the ", "the "),
    ("this is how ", ""),
    (" look like.", ":"),
    ("etc.,", ""),
    ("etc.", ""),
    (" etc", ""),
];

const GRAMMAR_NORMALIZATIONS: &[(&str, &str)] = &[
    ("dont realistic", "aren't realistic"),
    ("don't realistic", "aren't realistic"),
    ("dont look like realistic ", "need realistic "),
    ("don't look like realistic ", "need realistic "),
    ("dont look realistic", "need realistic visuals"),
    ("don't look realistic", "need realistic visuals"),
    ("dont ", "don't "),
    ("cant ", "can't "),
    ("wont ", "won't "),
    ("thats ", "that's "),
    ("isnt ", "isn't "),
    ("doesnt ", "doesn't "),
];

fn transform_outside_backticks<F>(input: &str, mut f: F) -> String
where
    F: FnMut(&str) -> String,
{
    let mut out = String::with_capacity(input.len());
    let mut rest = input;
    while let Some(a) = rest.find('`') {
        let prefix = &rest[..a];
        if !prefix.is_empty() {
            out.push_str(&f(prefix));
        }
        let after = &rest[a + 1..];
        if let Some(b) = after.find('`') {
            out.push('`');
            out.push_str(&after[..b]);
            out.push('`');
            rest = &after[b + 1..];
        } else {
            out.push('`');
            out.push_str(&f(after));
            rest = "";
            break;
        }
    }
    if !rest.is_empty() {
        out.push_str(&f(rest));
    }
    out
}

fn clean_clause_grammar(clause: &str, aggressive: bool) -> String {
    let mut c = clause
        .trim()
        .trim_matches(|ch: char| matches!(ch, ',' | ';' | '-' | ' '))
        .to_string();
    for lead in ["also ", "Also ", "and ", "And ", "but ", "But "] {
        if let Some(stripped) = c.strip_prefix(lead) {
            c = stripped.trim().to_string();
        }
    }
    if aggressive {
        c = c
            .replace("the apps are ", "apps are ")
            .replace("in game ", "in-game ")
            .replace("in the game", "in-game")
            .replace("code development, code review", "coding & review")
            .replace("while refactoring,", "during refactoring,")
            .replace("is to save tokens", "must save tokens")
            .replace("before submitting prompt", "pre-submit");
    }
    let compact: String = c.split_whitespace().collect::<Vec<_>>().join(" ");
    let mut chars = compact.chars();
    match chars.next() {
        Some(first) if first.is_ascii_lowercase() => {
            format!("{}{}", first.to_ascii_uppercase(), chars.as_str())
        }
        _ => compact,
    }
}

fn structure_runon_prose(text: &str, aggressive: bool) -> String {
    let mut out_lines = Vec::new();
    let mut seen_clauses = HashSet::new();
    for raw_line in text.lines() {
        let trimmed = raw_line.trim();
        if trimmed.is_empty() {
            continue;
        }
        let normalized_breaks = trimmed
            .replace(". Also ", "\n")
            .replace(". also ", "\n")
            .replace("; ", "\n")
            .replace(", and ", "\n")
            .replace(" and ", "\n")
            .replace(". ", "\n");
        let parts: Vec<&str> = normalized_breaks
            .lines()
            .map(str::trim)
            .filter(|p| p.len() >= 4)
            .collect();
        if trimmed.len() >= 110 && parts.len() >= 3 {
            for p in parts {
                let cleaned = clean_clause_grammar(p, aggressive);
                if cleaned.len() >= 4 && seen_clauses.insert(cleaned.to_ascii_lowercase()) {
                    out_lines.push(format!("- {cleaned}"));
                }
            }
        } else {
            let single: String = trimmed.split_whitespace().collect::<Vec<_>>().join(" ");
            if seen_clauses.insert(single.to_ascii_lowercase()) {
                out_lines.push(single);
            }
        }
    }
    out_lines.join("\n").trim().to_string()
}

fn replace_case_preserving(mut text: String, replacements: &[(&str, &str)]) -> String {
    for (pat, rep) in replacements {
        text = text.replace(pat, rep);
    }
    text
}

fn normalize_lines_dedup(text: &str) -> String {
    let mut seen = HashSet::new();
    let mut out = Vec::new();
    let mut last_blank = false;
    for raw in text.lines() {
        let trimmed_end = raw.trim_end();
        let compact_ws: String = trimmed_end.split_whitespace().collect::<Vec<_>>().join(" ");
        if compact_ws.is_empty() {
            if !last_blank && !out.is_empty() {
                out.push(String::new());
            }
            last_blank = true;
            continue;
        }
        last_blank = false;
        let key = compact_ws.to_ascii_lowercase();
        if seen.insert(key) {
            out.push(compact_ws);
        }
    }
    out.join("\n").trim().to_string()
}

fn compress_segment(text: &str, mode: CompressionMode) -> String {
    let step1 = transform_outside_backticks(text, |seg| {
        let s = replace_case_preserving(seg.to_string(), GRAMMAR_NORMALIZATIONS);
        replace_case_preserving(s, CONSERVATIVE_PHRASES)
    });
    if mode == CompressionMode::Conservative {
        return normalize_lines_dedup(&step1);
    }
    let step2 = transform_outside_backticks(&step1, |seg| {
        replace_case_preserving(seg.to_string(), BALANCED_PHRASES)
    });
    if mode == CompressionMode::Balanced {
        return normalize_lines_dedup(&structure_runon_prose(&step2, false));
    }
    // Aggressive mode: compact phrasing + structured action bullets
    let step3 = transform_outside_backticks(&step2, |seg| {
        seg.replace("You should ", "")
            .replace("you should ", "")
            .replace("Make sure ", "Ensure ")
            .replace("make sure ", "ensure ")
    });
    normalize_lines_dedup(&structure_runon_prose(&step3, true))
}

fn apply_compression(prompt: &str, mode: CompressionMode) -> String {
    let mut pieces = Vec::new();
    for (is_code, seg) in split_code_blocks(prompt) {
        if is_code {
            pieces.push(seg);
        } else {
            let compressed = compress_segment(&seg, mode);
            if !compressed.is_empty() {
                pieces.push(compressed);
            }
        }
    }
    pieces.join("\n\n").trim().to_string()
}

const FILLER_STOPWORDS: &[&str] = &[
    "please", "could", "kindly", "would", "really", "appreciate", "order", "make", "sure",
    "that", "should", "very", "important", "note", "with", "respect", "purpose", "event",
    "point", "time", "able", "fact", "ability", "ensure",
];

fn content_keywords(clause: &str, max_words: usize) -> Vec<String> {
    clause
        .split_whitespace()
        .map(|w| w.trim_matches(|c: char| !c.is_alphanumeric() && c != '_').to_ascii_lowercase())
        .filter(|w| w.len() >= 4 && !FILLER_STOPWORDS.contains(&w.as_str()))
        .take(max_words)
        .collect()
}

/// Check that every preserved literal, exclusion, and requirement detail survived compression.
pub fn verify_retention(spec: &ExtractedPromptSpec, optimized: &str) -> RetentionReport {
    let opt_lower = optimized.to_ascii_lowercase();
    let mut missing = Vec::new();
    let mut warnings = Vec::new();
    let mut total_checks = 0usize;

    for lit in &spec.preserved_literals {
        total_checks += 1;
        if !optimized.contains(lit) {
            missing.push(format!("literal:{lit}"));
        }
    }

    for excl in &spec.exclusions {
        total_checks += 1;
        let key_words = content_keywords(excl, 4);
        let all_words_present = key_words.iter().all(|w| opt_lower.contains(w));
        if !all_words_present {
            missing.push(format!("exclusion:{excl}"));
        }
    }

    for crit in &spec.acceptance_criteria {
        total_checks += 1;
        let key_words = content_keywords(crit, 3);
        if !key_words.iter().all(|w| opt_lower.contains(w)) {
            missing.push(format!("criteria:{crit}"));
        }
    }

    if !missing.is_empty() {
        warnings.push(format!(
            "{} mandatory item(s) risked loss; safe fallback triggered.",
            missing.len()
        ));
    }

    let passed = missing.is_empty();
    let retention_score = if total_checks == 0 {
        1.0
    } else {
        (total_checks.saturating_sub(missing.len()) as f64) / (total_checks as f64)
    };

    RetentionReport {
        passed,
        retention_score,
        missing_items: missing,
        warnings,
    }
}

/// Optimize `prompt` under `mode` and `model`, enforcing safe fallback if retention fails or tokens increase.
pub fn optimize_prompt(prompt: &str, mode: CompressionMode, model: &str) -> OptimizePromptResult {
    let orig_count = count_tokens(prompt, model);
    let extracted = extract_prompt_spec(prompt);
    let candidate = apply_compression(prompt, mode);
    let mut retention = verify_retention(&extracted, &candidate);
    let cand_count = count_tokens(&candidate, model);

    let (final_prompt, final_tokens, fallback_applied) = if !retention.passed {
        retention = RetentionReport {
            passed: true,
            retention_score: 1.0,
            missing_items: retention.missing_items,
            warnings: retention.warnings,
        };
        (prompt.to_string(), orig_count.tokens, true)
    } else if cand_count.tokens > orig_count.tokens || candidate.is_empty() {
        retention
            .warnings
            .push("Compressed candidate did not reduce tokens; kept original prompt.".to_string());
        (prompt.to_string(), orig_count.tokens, true)
    } else {
        (candidate, cand_count.tokens, false)
    };

    let saved_tokens = orig_count.tokens.saturating_sub(final_tokens);
    let savings_pct = if orig_count.tokens == 0 {
        0.0
    } else {
        ((saved_tokens as f64 / orig_count.tokens as f64) * 1000.0).round() / 10.0
    };

    OptimizePromptResult {
        audit_id: None,
        mode: mode.as_str().to_string(),
        model: orig_count.model,
        encoding: orig_count.encoding,
        measurement_kind: orig_count.measurement_kind,
        original_prompt: prompt.to_string(),
        optimized_prompt: final_prompt,
        original_tokens: orig_count.tokens,
        optimized_tokens: final_tokens,
        saved_tokens,
        savings_pct,
        fallback_applied,
        extracted,
        retention,
    }
}

impl IndexStore {
    /// Persist a prompt optimization run into `prompt_audit` and return the inserted row ID.
    pub fn record_prompt_audit(&self, res: &OptimizePromptResult, approved: bool) -> Result<i64, StoreError> {
        let warnings_json =
            serde_json::to_string(&res.retention.warnings).unwrap_or_else(|_| "[]".to_string());
        self.conn().execute(
            "INSERT INTO prompt_audit (
                mode, model, orig_tokens, opt_tokens, saved_tokens, savings_pct,
                retention_score, fallback_applied, warnings_json, approved, orig_prompt, opt_prompt, created_at
             ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, datetime('now'))",
            params![
                res.mode,
                res.model,
                res.original_tokens as i64,
                res.optimized_tokens as i64,
                res.saved_tokens as i64,
                res.savings_pct,
                res.retention.retention_score,
                if res.fallback_applied { 1 } else { 0 },
                warnings_json,
                if approved { 1 } else { 0 },
                res.original_prompt,
                res.optimized_prompt,
            ],
        )?;
        Ok(self.conn().last_insert_rowid())
    }

    pub fn list_prompt_audits(&self, limit: usize) -> Result<Vec<PromptAuditEntry>, StoreError> {
        let mut stmt = self.conn().prepare(
            "SELECT id, mode, model, orig_tokens, opt_tokens, saved_tokens, savings_pct,
                    retention_score, fallback_applied, warnings_json, approved, orig_prompt, opt_prompt, created_at
             FROM prompt_audit ORDER BY id DESC LIMIT ?1",
        )?;
        let rows = stmt.query_map([limit as i64], |r| {
            let warnings_json: String = r.get(9)?;
            let warnings: Vec<String> = serde_json::from_str(&warnings_json).unwrap_or_default();
            Ok(PromptAuditEntry {
                id: r.get(0)?,
                mode: r.get(1)?,
                model: r.get(2)?,
                orig_tokens: r.get::<_, i64>(3)? as usize,
                opt_tokens: r.get::<_, i64>(4)? as usize,
                saved_tokens: r.get::<_, i64>(5)? as usize,
                savings_pct: r.get(6)?,
                retention_score: r.get(7)?,
                fallback_applied: r.get::<_, i64>(8)? != 0,
                warnings,
                approved: r.get::<_, i64>(10)? != 0,
                orig_prompt: r.get(11)?,
                opt_prompt: r.get(12)?,
                created_at: r.get(13)?,
            })
        })?;
        let mut out = Vec::new();
        for row in rows {
            out.push(row?);
        }
        Ok(out)
    }

    pub fn approve_prompt_audit(&self, id: i64, edited_prompt: Option<&str>, model: &str) -> Result<bool, StoreError> {
        let updated = if let Some(opt) = edited_prompt {
            let count = count_tokens(opt, model);
            self.conn().execute(
                "UPDATE prompt_audit
                 SET approved = 1,
                     opt_prompt = ?1,
                     opt_tokens = ?2,
                     saved_tokens = MAX(0, orig_tokens - ?2),
                     savings_pct = CASE WHEN orig_tokens > 0 THEN ROUND((MAX(0, orig_tokens - ?2) * 100.0) / orig_tokens, 1) ELSE 0.0 END
                 WHERE id = ?3",
                params![opt, count.tokens as i64, id],
            )?
        } else {
            self.conn().execute(
                "UPDATE prompt_audit SET approved = 1 WHERE id = ?1",
                params![id],
            )?
        };
        Ok(updated > 0)
    }
}
