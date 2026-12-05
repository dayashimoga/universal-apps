//! Opt-in local Ollama & remote provider HTTP bridge returning measured provider token counts.

use crate::analytics::{redact_secrets, PrivacySettings, RecordUsageRequest};
use crate::store::IndexStore;
use crate::tokenizer::count_tokens;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};
use std::time::Duration;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum ProviderError {
    #[error("privacy policy blocked request: {0}")]
    PrivacyBlocked(String),
    #[error("daily token budget exceeded: {0}")]
    BudgetExceeded(String),
    #[error("invalid endpoint URL: {0}")]
    InvalidEndpoint(String),
    #[error("http transport failed: {0}")]
    Transport(String),
    #[error("provider response parse failed: {0}")]
    Parse(String),
    #[error("store error: {0}")]
    Store(#[from] crate::store::StoreError),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ProviderExecuteRequest {
    #[serde(default = "default_provider")]
    pub provider: String,
    #[serde(default)]
    pub endpoint: Option<String>,
    pub model: String,
    pub prompt: String,
    #[serde(default)]
    pub api_key: Option<String>,
    #[serde(default = "default_task_id")]
    pub task_id: String,
    #[serde(default)]
    pub orig_tokens: Option<usize>,
    #[serde(default)]
    pub avoided_context_tokens: usize,
    #[serde(default = "default_true")]
    pub redact_secrets: bool,
    #[serde(default)]
    pub cost_per_million_input: f64,
    #[serde(default)]
    pub cost_per_million_output: f64,
}

fn default_provider() -> String {
    "ollama".to_string()
}

fn default_task_id() -> String {
    "provider-run".to_string()
}

fn default_true() -> bool {
    true
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct ProviderExecuteResult {
    pub provider: String,
    pub model: String,
    pub endpoint: String,
    pub is_local_loopback: bool,
    pub measurement_type: String,
    pub response_text: String,
    pub provider_input_tokens: usize,
    pub provider_output_tokens: usize,
    pub measured_total_tokens: usize,
    pub cost_usd: f64,
    pub redactions_applied: usize,
    pub usage_event_id: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct OllamaProbeResult {
    pub available: bool,
    pub endpoint: String,
    pub models: Vec<String>,
    pub error: Option<String>,
}

/// Extract normalized HTTP(S) host without port so evil domains cannot spoof localhost.
pub fn is_loopback_endpoint(url: &str) -> bool {
    let trimmed = url.trim();
    let rest = if let Some(r) = trimmed.strip_prefix("http://") {
        r
    } else if let Some(r) = trimmed.strip_prefix("https://") {
        r
    } else {
        return false;
    };
    let authority = rest.split('/').next().unwrap_or("");
    if authority.is_empty() || authority.contains('@') {
        return false;
    }
    let host = if authority.starts_with('[') {
        authority
            .split(']')
            .next()
            .map(|h| h.trim_start_matches('['))
            .unwrap_or("")
    } else {
        authority.split(':').next().unwrap_or("")
    };
    matches!(
        host.to_ascii_lowercase().as_str(),
        "127.0.0.1" | "localhost" | "::1"
    )
}

pub fn resolve_endpoint(provider: &str, custom: Option<&str>) -> Result<String, ProviderError> {
    if let Some(ep) = custom {
        let clean = ep.trim();
        if !clean.is_empty() {
            if !clean.starts_with("http://") && !clean.starts_with("https://") {
                return Err(ProviderError::InvalidEndpoint(
                    "endpoint must start with http:// or https://".to_string(),
                ));
            }
            return Ok(clean.to_string());
        }
    }
    match provider.trim().to_ascii_lowercase().as_str() {
        "ollama" => Ok("http://127.0.0.1:11434/api/generate".to_string()),
        "openai" | "openai_compatible" => {
            Ok("https://api.openai.com/v1/chat/completions".to_string())
        }
        "anthropic" => Ok("https://api.anthropic.com/v1/messages".to_string()),
        other => Err(ProviderError::InvalidEndpoint(format!(
            "unsupported provider without explicit endpoint: {other}"
        ))),
    }
}

/// Enforce strict privacy and budget rules: loopback Ollama runs locally even under local_only.
pub fn enforce_provider_policy(
    runtime_local_only: bool,
    privacy: &PrivacySettings,
    budget_used_tokens: usize,
    endpoint: &str,
    planned_tokens: usize,
) -> Result<bool, ProviderError> {
    let is_loopback = is_loopback_endpoint(endpoint);
    if !is_loopback && (runtime_local_only || privacy.local_only || !privacy.allow_external_upload)
    {
        return Err(ProviderError::PrivacyBlocked(
            "remote provider endpoints require disabling local_only and enabling allow_external_upload; localhost Ollama remains permitted locally".to_string(),
        ));
    }
    if budget_used_tokens + planned_tokens > privacy.daily_token_budget {
        return Err(ProviderError::BudgetExceeded(format!(
            "planned {} tokens exceeds remaining daily budget (used {} / {})",
            planned_tokens, budget_used_tokens, privacy.daily_token_budget
        )));
    }
    Ok(is_loopback)
}

pub fn probe_ollama_models(endpoint: Option<&str>) -> OllamaProbeResult {
    let base = endpoint
        .map(|s| s.trim().trim_end_matches('/').to_string())
        .filter(|s| !s.is_empty())
        .unwrap_or_else(|| "http://127.0.0.1:11434".to_string());
    let tags_url = if base.ends_with("/api/tags") {
        base
    } else if let Some(prefix) = base.strip_suffix("/api/generate") {
        format!("{prefix}/api/tags")
    } else if let Some(prefix) = base.strip_suffix("/api/chat") {
        format!("{prefix}/api/tags")
    } else {
        format!("{base}/api/tags")
    };

    if !is_loopback_endpoint(&tags_url) {
        return OllamaProbeResult {
            available: false,
            endpoint: tags_url,
            models: Vec::new(),
            error: Some("Ollama probe only allows loopback endpoints".to_string()),
        };
    }

    let agent = ureq::Agent::config_builder()
        .timeout_global(Some(Duration::from_millis(900)))
        .build()
        .new_agent();

    match agent.get(&tags_url).call() {
        Ok(mut resp) => match resp
            .body_mut()
            .read_to_string()
            .map_err(|e| ProviderError::Parse(e.to_string()))
            .and_then(|s| serde_json::from_str::<Value>(&s).map_err(|e| ProviderError::Parse(e.to_string())))
        {
            Ok(json_val) => {
                let models = json_val
                    .get("models")
                    .and_then(|v| v.as_array())
                    .map(|arr| {
                        arr.iter()
                            .filter_map(|m| {
                                m.get("name")
                                    .or_else(|| m.get("model"))
                                    .and_then(|n| n.as_str())
                                    .map(|s| s.to_string())
                            })
                            .collect::<Vec<_>>()
                    })
                    .unwrap_or_default();
                OllamaProbeResult {
                    available: true,
                    endpoint: tags_url,
                    models,
                    error: None,
                }
            }
            Err(e) => OllamaProbeResult {
                available: false,
                endpoint: tags_url,
                models: Vec::new(),
                error: Some(format!("invalid JSON from Ollama tags: {e}")),
            },
        },
        Err(e) => OllamaProbeResult {
            available: false,
            endpoint: tags_url,
            models: Vec::new(),
            error: Some(e.to_string()),
        },
    }
}

fn parse_provider_payload(
    provider_kind: &str,
    body: &Value,
) -> Result<(String, usize, usize), ProviderError> {
    if provider_kind == "ollama" {
        let text = body
            .get("response")
            .and_then(|v| v.as_str())
            .or_else(|| {
                body.get("message")
                    .and_then(|m| m.get("content"))
                    .and_then(|v| v.as_str())
            })
            .unwrap_or("")
            .to_string();
        let in_tok = body
            .get("prompt_eval_count")
            .and_then(|v| v.as_u64())
            .unwrap_or(0) as usize;
        let out_tok = body
            .get("eval_count")
            .and_then(|v| v.as_u64())
            .unwrap_or(0) as usize;
        return Ok((text, in_tok, out_tok));
    }

    if provider_kind == "anthropic" {
        let text = body
            .get("content")
            .and_then(|c| c.as_array())
            .and_then(|arr| arr.first())
            .and_then(|item| item.get("text"))
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        let usage = body.get("usage");
        let in_tok = usage
            .and_then(|u| u.get("input_tokens"))
            .and_then(|v| v.as_u64())
            .unwrap_or(0) as usize;
        let out_tok = usage
            .and_then(|u| u.get("output_tokens"))
            .and_then(|v| v.as_u64())
            .unwrap_or(0) as usize;
        return Ok((text, in_tok, out_tok));
    }

    // OpenAI / OpenAI-compatible
    let text = body
        .get("choices")
        .and_then(|c| c.as_array())
        .and_then(|arr| arr.first())
        .and_then(|choice| {
            choice
                .get("message")
                .and_then(|m| m.get("content"))
                .or_else(|| choice.get("text"))
        })
        .and_then(|v| v.as_str())
        .unwrap_or("")
        .to_string();
    let usage = body.get("usage");
    let in_tok = usage
        .and_then(|u| u.get("prompt_tokens").or_else(|| u.get("input_tokens")))
        .and_then(|v| v.as_u64())
        .unwrap_or(0) as usize;
    let out_tok = usage
        .and_then(|u| u.get("completion_tokens").or_else(|| u.get("output_tokens")))
        .and_then(|v| v.as_u64())
        .unwrap_or(0) as usize;
    if text.is_empty() && in_tok == 0 && out_tok == 0 {
        return Err(ProviderError::Parse(
            "response JSON missing recognized content and token usage fields".to_string(),
        ));
    }
    Ok((text, in_tok, out_tok))
}

/// Execute an opt-in local Ollama or remote API call and persist exact measured token usage.
pub fn execute_provider_request(
    store: &IndexStore,
    runtime_local_only: bool,
    req: &ProviderExecuteRequest,
) -> Result<ProviderExecuteResult, ProviderError> {
    if req.prompt.trim().is_empty() || req.model.trim().is_empty() {
        return Err(ProviderError::InvalidEndpoint(
            "model and non-empty prompt are required".to_string(),
        ));
    }

    let endpoint = resolve_endpoint(&req.provider, req.endpoint.as_deref())?;
    let summary = store.analytics_summary(1)?;
    let planned_prompt = if req.redact_secrets {
        redact_secrets(&req.prompt)
    } else {
        crate::analytics::RedactionResult {
            redacted_text: req.prompt.clone(),
            redactions_count: 0,
            rule_hits: Vec::new(),
        }
    };
    let est_in = count_tokens(&planned_prompt.redacted_text, &req.model).tokens;
    let is_loopback = enforce_provider_policy(
        runtime_local_only,
        &summary.privacy,
        summary.budget_used_tokens,
        &endpoint,
        est_in,
    )?;

    let pkind = req.provider.trim().to_ascii_lowercase();
    let payload = match pkind.as_str() {
        "ollama" => json!({
            "model": req.model.trim(),
            "prompt": planned_prompt.redacted_text,
            "stream": false
        }),
        "anthropic" => json!({
            "model": req.model.trim(),
            "max_tokens": 1024,
            "messages": [{"role": "user", "content": planned_prompt.redacted_text}]
        }),
        _ => json!({
            "model": req.model.trim(),
            "messages": [{"role": "user", "content": planned_prompt.redacted_text}]
        }),
    };

    let agent = ureq::Agent::config_builder()
        .timeout_global(Some(Duration::from_secs(20)))
        .build()
        .new_agent();

    let mut request = agent.post(&endpoint).header("Content-Type", "application/json");
    if let Some(key) = req.api_key.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
        if pkind == "anthropic" {
            request = request
                .header("x-api-key", key)
                .header("anthropic-version", "2023-06-01");
        } else {
            request = request.header("Authorization", &format!("Bearer {key}"));
        }
    }

    let body_bytes = serde_json::to_vec(&payload).map_err(|e| ProviderError::Parse(e.to_string()))?;
    let mut response = request
        .send(body_bytes.as_slice())
        .map_err(|e| ProviderError::Transport(e.to_string()))?;

    let resp_text = response
        .body_mut()
        .read_to_string()
        .map_err(|e| ProviderError::Parse(e.to_string()))?;
    let resp_json: Value =
        serde_json::from_str(&resp_text).map_err(|e| ProviderError::Parse(e.to_string()))?;

    let (response_text, in_tok, out_tok) = parse_provider_payload(&pkind, &resp_json)?;
    let cost_usd = if is_loopback && req.cost_per_million_input == 0.0 {
        0.0
    } else {
        let raw = (in_tok as f64 / 1_000_000.0) * req.cost_per_million_input
            + (out_tok as f64 / 1_000_000.0) * req.cost_per_million_output;
        (raw * 1_000_000.0).round() / 1_000_000.0
    };

    let usage_req = RecordUsageRequest {
        task_id: req.task_id.clone(),
        model: req.model.trim().to_string(),
        measurement_type: "measured_provider".to_string(),
        orig_tokens: req.orig_tokens.unwrap_or(est_in),
        opt_tokens: in_tok,
        avoided_context_tokens: req.avoided_context_tokens,
        provider_input_tokens: in_tok,
        provider_output_tokens: out_tok,
        cost_usd,
    };
    let event_id = store.record_usage_event(&usage_req)?;

    Ok(ProviderExecuteResult {
        provider: pkind,
        model: req.model.trim().to_string(),
        endpoint,
        is_local_loopback: is_loopback,
        measurement_type: "measured_provider".to_string(),
        response_text,
        provider_input_tokens: in_tok,
        provider_output_tokens: out_tok,
        measured_total_tokens: in_tok + out_tok,
        cost_usd,
        redactions_applied: planned_prompt.redactions_count,
        usage_event_id: event_id,
    })
}
