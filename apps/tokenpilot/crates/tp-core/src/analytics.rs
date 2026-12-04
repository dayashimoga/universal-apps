//! Local analytics, measured-vs-estimated token accounting, budget caps, and secret redaction.

use crate::store::{IndexStore, StoreError};
use rusqlite::params;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RecordUsageRequest {
    pub task_id: String,
    pub model: String,
    /// "measured_provider" | "estimated_local"
    pub measurement_type: String,
    #[serde(default)]
    pub orig_tokens: usize,
    #[serde(default)]
    pub opt_tokens: usize,
    #[serde(default)]
    pub avoided_context_tokens: usize,
    #[serde(default)]
    pub provider_input_tokens: usize,
    #[serde(default)]
    pub provider_output_tokens: usize,
    #[serde(default)]
    pub cost_usd: f64,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct UsageEvent {
    pub id: i64,
    pub task_id: String,
    pub model: String,
    pub measurement_type: String,
    pub orig_tokens: usize,
    pub opt_tokens: usize,
    pub saved_tokens: usize,
    pub avoided_context_tokens: usize,
    pub provider_input_tokens: usize,
    pub provider_output_tokens: usize,
    pub cost_usd: f64,
    pub created_at: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ModelBreakdown {
    pub model: String,
    pub events: usize,
    pub estimated_saved_tokens: usize,
    pub measured_provider_tokens: usize,
    pub cost_usd: f64,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct PrivacySettings {
    pub local_only: bool,
    pub daily_token_budget: usize,
    pub allow_external_upload: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct AnalyticsSummary {
    pub total_events: usize,
    pub total_original_tokens: usize,
    pub total_optimized_tokens: usize,
    pub estimated_saved_tokens: usize,
    pub repeated_context_avoided: usize,
    pub measured_provider_input_tokens: usize,
    pub measured_provider_output_tokens: usize,
    pub total_cost_usd: f64,
    pub privacy: PrivacySettings,
    pub budget_used_tokens: usize,
    pub budget_remaining_tokens: usize,
    pub budget_exceeded: bool,
    pub by_model: Vec<ModelBreakdown>,
    pub recent_events: Vec<UsageEvent>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct RedactionResult {
    pub redacted_text: String,
    pub redactions_count: usize,
    pub rule_hits: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct UploadGateResult {
    pub allowed: bool,
    pub reason: String,
}

fn redact_token_prefix(
    text: &str,
    prefix: &str,
    min_tail: usize,
    label: &str,
    hits: &mut Vec<String>,
) -> (String, usize) {
    let mut out = String::with_capacity(text.len());
    let mut rest = text;
    let mut count = 0usize;
    while let Some(pos) = rest.find(prefix) {
        out.push_str(&rest[..pos]);
        let after = &rest[pos + prefix.len()..];
        let tail_len = after
            .chars()
            .take_while(|c| c.is_ascii_alphanumeric() || *c == '_' || *c == '-')
            .count();
        if tail_len >= min_tail {
            out.push_str("[REDACTED_");
            out.push_str(label);
            out.push(']');
            if !hits.contains(&label.to_string()) {
                hits.push(label.to_string());
            }
            count += 1;
            rest = &after[tail_len..];
        } else {
            out.push_str(prefix);
            rest = after;
        }
    }
    out.push_str(rest);
    (out, count)
}

/// Redact API tokens, AWS keys, and PEM private keys before optional external transmission.
pub fn redact_secrets(input: &str) -> RedactionResult {
    let mut text = input.to_string();
    let mut hits = Vec::new();
    let mut count = 0usize;

    for (prefix, min_tail, label) in [
        ("ghp_", 16, "GITHUB_TOKEN"),
        ("gho_", 16, "GITHUB_TOKEN"),
        ("github_pat_", 16, "GITHUB_PAT"),
        ("sk-", 16, "API_KEY"),
        ("AKIA", 12, "AWS_KEY"),
    ] {
        let (next, c) = redact_token_prefix(&text, prefix, min_tail, label, &mut hits);
        text = next;
        count += c;
    }

    if let Some(begin) = text.find("-----BEGIN ") {
        if let Some(end_marker_rel) = text[begin..].find("PRIVATE KEY-----") {
            let after_begin = begin + end_marker_rel + "PRIVATE KEY-----".len();
            if let Some(end_block_rel) = text[after_begin..].find("-----END ") {
                let tail_start = after_begin + end_block_rel + 9;
                let close_end = text[tail_start..]
                    .find("-----")
                    .map(|k| tail_start + k + 5)
                    .unwrap_or(text.len());
                text.replace_range(begin..close_end.min(text.len()), "[REDACTED_PRIVATE_KEY]");
                hits.push("PRIVATE_KEY".to_string());
                count += 1;
            }
        }
    }

    RedactionResult {
        redacted_text: text,
        redactions_count: count,
        rule_hits: hits,
    }
}

impl IndexStore {
    pub fn get_privacy_settings(&self) -> Result<PrivacySettings, StoreError> {
        self.conn().execute(
            "INSERT OR IGNORE INTO privacy_settings (id, local_only, daily_token_budget, allow_external_upload)
             VALUES (1, 1, 100000, 0)",
            [],
        )?;
        let row = self.conn().query_row(
            "SELECT local_only, daily_token_budget, allow_external_upload FROM privacy_settings WHERE id = 1",
            [],
            |r| {
                Ok(PrivacySettings {
                    local_only: r.get::<_, i64>(0)? != 0,
                    daily_token_budget: r.get::<_, i64>(1)? as usize,
                    allow_external_upload: r.get::<_, i64>(2)? != 0,
                })
            },
        )?;
        Ok(row)
    }

    pub fn update_privacy_settings(&self, settings: &PrivacySettings) -> Result<PrivacySettings, StoreError> {
        let effective_upload = !settings.local_only && settings.allow_external_upload;
        self.conn().execute(
            "INSERT INTO privacy_settings (id, local_only, daily_token_budget, allow_external_upload)
             VALUES (1, ?1, ?2, ?3)
             ON CONFLICT(id) DO UPDATE SET
               local_only = excluded.local_only,
               daily_token_budget = excluded.daily_token_budget,
               allow_external_upload = excluded.allow_external_upload",
            params![
                if settings.local_only { 1 } else { 0 },
                settings.daily_token_budget as i64,
                if effective_upload { 1 } else { 0 },
            ],
        )?;
        self.get_privacy_settings()
    }

    pub fn record_usage_event(&self, req: &RecordUsageRequest) -> Result<i64, StoreError> {
        let saved = req.orig_tokens.saturating_sub(req.opt_tokens);
        self.conn().execute(
            "INSERT INTO usage_events (
                task_id, model, measurement_type, orig_tokens, opt_tokens, saved_tokens,
                avoided_context_tokens, provider_input_tokens, provider_output_tokens, cost_usd, created_at
             ) VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, datetime('now'))",
            params![
                req.task_id,
                req.model,
                req.measurement_type,
                req.orig_tokens as i64,
                req.opt_tokens as i64,
                saved as i64,
                req.avoided_context_tokens as i64,
                req.provider_input_tokens as i64,
                req.provider_output_tokens as i64,
                req.cost_usd,
            ],
        )?;
        Ok(self.conn().last_insert_rowid())
    }

    pub fn analytics_summary(&self, recent_limit: usize) -> Result<AnalyticsSummary, StoreError> {
        let privacy = self.get_privacy_settings()?;
        let mut stmt = self.conn().prepare(
            "SELECT id, task_id, model, measurement_type, orig_tokens, opt_tokens, saved_tokens,
                    avoided_context_tokens, provider_input_tokens, provider_output_tokens, cost_usd, created_at
             FROM usage_events ORDER BY id DESC",
        )?;
        let rows = stmt.query_map([], |r| {
            Ok(UsageEvent {
                id: r.get(0)?,
                task_id: r.get(1)?,
                model: r.get(2)?,
                measurement_type: r.get(3)?,
                orig_tokens: r.get::<_, i64>(4)? as usize,
                opt_tokens: r.get::<_, i64>(5)? as usize,
                saved_tokens: r.get::<_, i64>(6)? as usize,
                avoided_context_tokens: r.get::<_, i64>(7)? as usize,
                provider_input_tokens: r.get::<_, i64>(8)? as usize,
                provider_output_tokens: r.get::<_, i64>(9)? as usize,
                cost_usd: r.get(10)?,
                created_at: r.get(11)?,
            })
        })?;

        let mut total_events = 0usize;
        let mut total_original_tokens = 0usize;
        let mut total_optimized_tokens = 0usize;
        let mut estimated_saved_tokens = 0usize;
        let mut repeated_context_avoided = 0usize;
        let mut measured_in = 0usize;
        let mut measured_out = 0usize;
        let mut total_cost_usd = 0.0_f64;
        let mut recent_events = Vec::new();
        let mut model_map: BTreeMap<String, ModelBreakdown> = BTreeMap::new();

        for row in rows {
            let ev = row?;
            total_events += 1;
            total_original_tokens += ev.orig_tokens;
            total_optimized_tokens += ev.opt_tokens;
            estimated_saved_tokens += ev.saved_tokens;
            repeated_context_avoided += ev.avoided_context_tokens;
            if ev.measurement_type == "measured_provider" {
                measured_in += ev.provider_input_tokens;
                measured_out += ev.provider_output_tokens;
            }
            total_cost_usd += ev.cost_usd;

            let entry = model_map.entry(ev.model.clone()).or_insert(ModelBreakdown {
                model: ev.model.clone(),
                events: 0,
                estimated_saved_tokens: 0,
                measured_provider_tokens: 0,
                cost_usd: 0.0,
            });
            entry.events += 1;
            entry.estimated_saved_tokens += ev.saved_tokens;
            if ev.measurement_type == "measured_provider" {
                entry.measured_provider_tokens += ev.provider_input_tokens + ev.provider_output_tokens;
            }
            entry.cost_usd += ev.cost_usd;

            if recent_events.len() < recent_limit {
                recent_events.push(ev);
            }
        }

        let budget_used_tokens = if measured_in + measured_out > 0 {
            measured_in + measured_out
        } else {
            total_optimized_tokens
        };
        let budget_remaining_tokens = privacy.daily_token_budget.saturating_sub(budget_used_tokens);
        let budget_exceeded = budget_used_tokens > privacy.daily_token_budget;

        Ok(AnalyticsSummary {
            total_events,
            total_original_tokens,
            total_optimized_tokens,
            estimated_saved_tokens,
            repeated_context_avoided,
            measured_provider_input_tokens: measured_in,
            measured_provider_output_tokens: measured_out,
            total_cost_usd: (total_cost_usd * 10000.0).round() / 10000.0,
            privacy,
            budget_used_tokens,
            budget_remaining_tokens,
            budget_exceeded,
            by_model: model_map.into_values().collect(),
            recent_events,
        })
    }

    pub fn check_upload_allowed(&self, planned_tokens: usize) -> Result<UploadGateResult, StoreError> {
        let summary = self.analytics_summary(1)?;
        if summary.privacy.local_only || !summary.privacy.allow_external_upload {
            return Ok(UploadGateResult {
                allowed: false,
                reason: "Blocked by local-only privacy policy; enable explicit remote opt-in to upload.".to_string(),
            });
        }
        if summary.budget_used_tokens + planned_tokens > summary.privacy.daily_token_budget {
            return Ok(UploadGateResult {
                allowed: false,
                reason: "Blocked by daily token budget ceiling.".to_string(),
            });
        }
        Ok(UploadGateResult {
            allowed: true,
            reason: "Authorized under current privacy and budget policy.".to_string(),
        })
    }
}
