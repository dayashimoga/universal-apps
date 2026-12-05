//! Core engine, Tree-sitter AST indexer, SQLite/FTS5 store, and JSON-RPC contract for TokenPilot.

pub mod analytics;
pub mod graph;
pub mod intel;
pub mod memory;
pub mod parser;
pub mod prompt;
pub mod provider;
pub mod retrieval;
pub mod semantic;
pub mod store;
pub mod tokenizer;
pub mod walker;

use analytics::{redact_secrets, PrivacySettings, RecordUsageRequest};
use intel::{decompose_task, list_prompt_templates, recommend_model_route};
use memory::PutMemoryRequest;
use prompt::{extract_prompt_spec, optimize_prompt, CompressionMode};
use provider::{execute_provider_request, probe_ollama_models, ProviderError, ProviderExecuteRequest};
use retrieval::ContextRequest;
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::path::PathBuf;
use store::IndexStore;
use thiserror::Error;

pub const PROTOCOL_VERSION: &str = "1.0.0";
pub const CORE_VERSION: &str = env!("CARGO_PKG_VERSION");

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CoreConfig {
    pub workspace_root: PathBuf,
    pub local_only: bool,
}

impl CoreConfig {
    pub fn new(workspace_root: PathBuf, local_only: bool) -> Result<Self, CoreError> {
        if workspace_root.as_os_str().is_empty() {
            return Err(CoreError::InvalidConfig(
                "workspace_root cannot be empty".into(),
            ));
        }
        Ok(Self {
            workspace_root,
            local_only,
        })
    }

    pub fn db_path(&self) -> PathBuf {
        IndexStore::default_db_path(&self.workspace_root)
    }
}

#[derive(Debug, Error, PartialEq, Eq)]
pub enum CoreError {
    #[error("invalid configuration: {0}")]
    InvalidConfig(String),
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct HealthStatus {
    pub status: String,
    pub core_version: String,
    pub protocol_version: String,
    pub local_only: bool,
    pub workspace_root: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RpcRequest {
    pub jsonrpc: String,
    pub id: Option<Value>,
    pub method: String,
    #[serde(default)]
    pub params: Value,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct RpcError {
    pub code: i32,
    pub message: String,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct RpcResponse {
    pub jsonrpc: String,
    pub id: Value,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub result: Option<Value>,
    #[serde(skip_serializing_if = "Option::is_none")]
    pub error: Option<RpcError>,
}

impl RpcResponse {
    pub fn ok(id: Value, result: Value) -> Self {
        Self {
            jsonrpc: "2.0".to_string(),
            id,
            result: Some(result),
            error: None,
        }
    }

    pub fn err(id: Value, code: i32, message: impl Into<String>) -> Self {
        Self {
            jsonrpc: "2.0".to_string(),
            id,
            result: None,
            error: Some(RpcError {
                code,
                message: message.into(),
            }),
        }
    }
}

/// Evaluate a single newline-delimited JSON-RPC request against `CoreConfig`.
pub fn handle_rpc_line(line: &str, config: &CoreConfig) -> RpcResponse {
    let req: RpcRequest = match serde_json::from_str(line) {
        Ok(parsed) => parsed,
        Err(err) => return RpcResponse::err(Value::Null, -32700, format!("parse error: {err}")),
    };

    let req_id = req.id.unwrap_or(Value::Null);
    if req.jsonrpc != "2.0" {
        return RpcResponse::err(req_id, -32600, "jsonrpc field must be '2.0'");
    }

    match req.method.as_str() {
        "health.ping" => {
            let status = HealthStatus {
                status: "ok".to_string(),
                core_version: CORE_VERSION.to_string(),
                protocol_version: PROTOCOL_VERSION.to_string(),
                local_only: config.local_only,
                workspace_root: config.workspace_root.to_string_lossy().into_owned(),
            };
            RpcResponse::ok(req_id, serde_json::to_value(status).unwrap_or(Value::Null))
        }
        "workspace.info" => RpcResponse::ok(
            req_id,
            serde_json::json!({
                "workspace_root": config.workspace_root.to_string_lossy(),
                "local_only": config.local_only,
                "capabilities": [
                    "health.ping", "workspace.info", "workspace.read_file",
                    "index.run", "index.status", "symbols.search", "semantic.search",
                    "graph.export", "graph.neighbors", "graph.trace", "context.pack",
                    "memory.put", "memory.list", "memory.get", "memory.delete",
                    "prompt.extract", "prompt.optimize", "prompt.audit.list", "prompt.audit.approve",
                    "analytics.record", "analytics.summary", "privacy.get", "privacy.set", "privacy.redact", "privacy.upload_gate",
                    "provider.models", "provider.execute",
                    "intel.explain", "intel.impact", "intel.rca", "intel.review", "intel.select_tests", "intel.decompose", "intel.templates", "intel.route"
                ]
            }),
        ),
        "workspace.read_file" => {
            let rel_path = req.params.get("rel_path").and_then(|v| v.as_str()).unwrap_or("");
            if rel_path.is_empty() || std::path::Path::new(rel_path).is_absolute() {
                return RpcResponse::err(req_id, -32602, "rel_path must be a relative workspace path");
            }
            let Ok(ws_canon) = std::fs::canonicalize(&config.workspace_root) else {
                return RpcResponse::err(req_id, -32000, "invalid workspace_root");
            };
            let Ok(file_canon) = std::fs::canonicalize(ws_canon.join(rel_path)) else {
                return RpcResponse::err(req_id, -32000, format!("file not found: {rel_path}"));
            };
            if !file_canon.starts_with(&ws_canon) {
                return RpcResponse::err(req_id, -32602, "path traversal outside workspace_root denied");
            }
            let start_line = req.params.get("start_line").and_then(|v| v.as_u64()).unwrap_or(1).max(1) as usize;
            let max_lines = req.params.get("max_lines").and_then(|v| v.as_u64()).unwrap_or(140).clamp(10, 300) as usize;
            match std::fs::read_to_string(&file_canon) {
                Ok(text) => {
                    let all_lines: Vec<&str> = text.lines().collect();
                    let total_lines = all_lines.len();
                    let s_idx = start_line.saturating_sub(1).min(total_lines);
                    let e_idx = (s_idx + max_lines).min(total_lines);
                    let slice: Vec<Value> = all_lines[s_idx..e_idx]
                        .iter()
                        .enumerate()
                        .map(|(i, l)| serde_json::json!({ "line": s_idx + i + 1, "text": l }))
                        .collect();
                    let ext = file_canon.extension().and_then(|e| e.to_str()).unwrap_or("");
                    RpcResponse::ok(
                        req_id,
                        serde_json::json!({
                            "rel_path": rel_path,
                            "extension": ext,
                            "start_line": s_idx + 1,
                            "end_line": e_idx,
                            "total_lines": total_lines,
                            "lines": slice
                        }),
                    )
                }
                Err(e) => RpcResponse::err(req_id, -32000, format!("read error: {e}")),
            }
        }
        "index.run" => match IndexStore::open(config.db_path())
            .and_then(|mut s| s.index_workspace(&config.workspace_root))
        {
            Ok(stats) => RpcResponse::ok(req_id, serde_json::to_value(stats).unwrap_or(Value::Null)),
            Err(e) => RpcResponse::err(req_id, -32000, format!("index error: {e}")),
        },
        "index.status" => match IndexStore::open(config.db_path())
            .and_then(|s| s.index_status(&config.workspace_root))
        {
            Ok(status) => {
                RpcResponse::ok(req_id, serde_json::to_value(status).unwrap_or(Value::Null))
            }
            Err(e) => RpcResponse::err(req_id, -32000, format!("status error: {e}")),
        },
        "symbols.search" => {
            let query = req.params.get("query").and_then(|v| v.as_str()).unwrap_or("");
            let limit = req.params.get("limit").and_then(|v| v.as_u64()).unwrap_or(20) as usize;
            match IndexStore::open(config.db_path()).and_then(|s| s.search_fts(query, limit)) {
                Ok(matches) => {
                    RpcResponse::ok(req_id, serde_json::json!({ "matches": matches }))
                }
                Err(e) => RpcResponse::err(req_id, -32000, format!("search error: {e}")),
            }
        }
        "semantic.search" => {
            let query = req.params.get("query").and_then(|v| v.as_str()).unwrap_or("");
            let limit = req.params.get("limit").and_then(|v| v.as_u64()).unwrap_or(12) as usize;
            match IndexStore::open(config.db_path()).and_then(|s| s.search_semantic(query, limit)) {
                Ok(matches) => {
                    RpcResponse::ok(req_id, serde_json::json!({ "matches": matches }))
                }
                Err(e) => RpcResponse::err(req_id, -32000, format!("semantic search error: {e}")),
            }
        }
        "graph.export" => {
            let prefix = req.params.get("filter_prefix").and_then(|v| v.as_str());
            let include_calls = req
                .params
                .get("include_calls")
                .and_then(|v| v.as_bool())
                .unwrap_or(true);
            match IndexStore::open(config.db_path())
                .and_then(|s| s.build_knowledge_graph(prefix, include_calls))
            {
                Ok(g) => RpcResponse::ok(req_id, serde_json::to_value(g).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("graph error: {e}")),
            }
        }
        "graph.neighbors" => {
            let target = req.params.get("target").and_then(|v| v.as_str()).unwrap_or("");
            let depth = req.params.get("depth").and_then(|v| v.as_u64()).unwrap_or(1) as usize;
            match IndexStore::open(config.db_path()).and_then(|s| s.subgraph_neighbors(target, depth))
            {
                Ok(g) => RpcResponse::ok(req_id, serde_json::to_value(g).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("neighbors error: {e}")),
            }
        }
        "graph.trace" => {
            let req_code = req
                .params
                .get("requirement_id")
                .and_then(|v| v.as_str())
                .unwrap_or("");
            match IndexStore::open(config.db_path()).and_then(|s| s.trace_requirement(req_code)) {
                Ok(r) => RpcResponse::ok(req_id, serde_json::to_value(r).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("trace error: {e}")),
            }
        }
        "context.pack" => {
            let ctx_req: ContextRequest = match serde_json::from_value(req.params) {
                Ok(r) => r,
                Err(e) => {
                    return RpcResponse::err(req_id, -32602, format!("invalid context params: {e}"));
                }
            };
            match IndexStore::open(config.db_path())
                .and_then(|s| s.build_context_pack(&config.workspace_root, &ctx_req))
            {
                Ok(pack) => {
                    RpcResponse::ok(req_id, serde_json::to_value(pack).unwrap_or(Value::Null))
                }
                Err(e) => RpcResponse::err(req_id, -32000, format!("context error: {e}")),
            }
        }
        "memory.put" => {
            let put_req: PutMemoryRequest = match serde_json::from_value(req.params) {
                Ok(r) => r,
                Err(e) => {
                    return RpcResponse::err(req_id, -32602, format!("invalid memory params: {e}"));
                }
            };
            match IndexStore::open(config.db_path()).and_then(|s| {
                s.put_memory(
                    &config.workspace_root,
                    &put_req.category,
                    &put_req.key,
                    &put_req.content,
                    &put_req.source_refs,
                )?;
                s.get_memory(&config.workspace_root, &put_req.key)
            }) {
                Ok(entry) => {
                    RpcResponse::ok(req_id, serde_json::to_value(entry).unwrap_or(Value::Null))
                }
                Err(e) => RpcResponse::err(req_id, -32000, format!("memory put error: {e}")),
            }
        }
        "memory.list" => {
            let category = req.params.get("category").and_then(|v| v.as_str());
            let include_stale = req
                .params
                .get("include_stale")
                .and_then(|v| v.as_bool())
                .unwrap_or(true);
            match IndexStore::open(config.db_path())
                .and_then(|s| s.list_memories(&config.workspace_root, category, include_stale))
            {
                Ok(entries) => {
                    RpcResponse::ok(req_id, serde_json::json!({ "entries": entries }))
                }
                Err(e) => RpcResponse::err(req_id, -32000, format!("memory list error: {e}")),
            }
        }
        "memory.get" => {
            let key = req.params.get("key").and_then(|v| v.as_str()).unwrap_or("");
            match IndexStore::open(config.db_path())
                .and_then(|s| s.get_memory(&config.workspace_root, key))
            {
                Ok(entry) => {
                    RpcResponse::ok(req_id, serde_json::to_value(entry).unwrap_or(Value::Null))
                }
                Err(e) => RpcResponse::err(req_id, -32000, format!("memory get error: {e}")),
            }
        }
        "memory.delete" => {
            let key = req.params.get("key").and_then(|v| v.as_str()).unwrap_or("");
            match IndexStore::open(config.db_path()).and_then(|s| s.delete_memory(key)) {
                Ok(deleted) => RpcResponse::ok(req_id, serde_json::json!({ "deleted": deleted })),
                Err(e) => RpcResponse::err(req_id, -32000, format!("memory delete error: {e}")),
            }
        }
        "prompt.extract" => {
            let text = req.params.get("prompt").and_then(|v| v.as_str()).unwrap_or("");
            let spec = extract_prompt_spec(text);
            RpcResponse::ok(req_id, serde_json::to_value(spec).unwrap_or(Value::Null))
        }
        "prompt.optimize" => {
            let text = req.params.get("prompt").and_then(|v| v.as_str()).unwrap_or("");
            let mode_str = req
                .params
                .get("mode")
                .and_then(|v| v.as_str())
                .unwrap_or("balanced");
            let model = req
                .params
                .get("model")
                .and_then(|v| v.as_str())
                .unwrap_or("gpt-4o");
            let record = req
                .params
                .get("record_audit")
                .and_then(|v| v.as_bool())
                .unwrap_or(true);
            let mode = match CompressionMode::parse(mode_str) {
                Ok(m) => m,
                Err(e) => return RpcResponse::err(req_id, -32602, e),
            };
            let mut res = optimize_prompt(text, mode, model);
            if record {
                if let Ok(store) = IndexStore::open(config.db_path()) {
                    if let Ok(id) = store.record_prompt_audit(&res, false) {
                        res.audit_id = Some(id);
                    }
                }
            }
            RpcResponse::ok(req_id, serde_json::to_value(res).unwrap_or(Value::Null))
        }
        "prompt.audit.list" => {
            let limit = req.params.get("limit").and_then(|v| v.as_u64()).unwrap_or(20) as usize;
            match IndexStore::open(config.db_path()).and_then(|s| s.list_prompt_audits(limit)) {
                Ok(entries) => {
                    RpcResponse::ok(req_id, serde_json::json!({ "entries": entries }))
                }
                Err(e) => RpcResponse::err(req_id, -32000, format!("audit list error: {e}")),
            }
        }
        "prompt.audit.approve" => {
            let id = req.params.get("id").and_then(|v| v.as_i64()).unwrap_or(0);
            let edited = req.params.get("edited_prompt").and_then(|v| v.as_str());
            let model = req
                .params
                .get("model")
                .and_then(|v| v.as_str())
                .unwrap_or("gpt-4o");
            match IndexStore::open(config.db_path())
                .and_then(|s| s.approve_prompt_audit(id, edited, model))
            {
                Ok(approved) => RpcResponse::ok(req_id, serde_json::json!({ "approved": approved })),
                Err(e) => RpcResponse::err(req_id, -32000, format!("audit approve error: {e}")),
            }
        }
        "analytics.record" => {
            let rec: RecordUsageRequest = match serde_json::from_value(req.params) {
                Ok(r) => r,
                Err(e) => {
                    return RpcResponse::err(req_id, -32602, format!("invalid usage params: {e}"));
                }
            };
            match IndexStore::open(config.db_path()).and_then(|s| s.record_usage_event(&rec)) {
                Ok(id) => RpcResponse::ok(req_id, serde_json::json!({ "event_id": id })),
                Err(e) => RpcResponse::err(req_id, -32000, format!("analytics record error: {e}")),
            }
        }
        "analytics.summary" => {
            let limit = req.params.get("limit").and_then(|v| v.as_u64()).unwrap_or(20) as usize;
            match IndexStore::open(config.db_path()).and_then(|s| s.analytics_summary(limit)) {
                Ok(sum) => RpcResponse::ok(req_id, serde_json::to_value(sum).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("analytics error: {e}")),
            }
        }
        "privacy.get" => match IndexStore::open(config.db_path()).and_then(|s| s.get_privacy_settings()) {
            Ok(p) => RpcResponse::ok(req_id, serde_json::to_value(p).unwrap_or(Value::Null)),
            Err(e) => RpcResponse::err(req_id, -32000, format!("privacy get error: {e}")),
        },
        "privacy.set" => {
            let settings: PrivacySettings = match serde_json::from_value(req.params) {
                Ok(s) => s,
                Err(e) => {
                    return RpcResponse::err(req_id, -32602, format!("invalid privacy params: {e}"));
                }
            };
            match IndexStore::open(config.db_path())
                .and_then(|s| s.update_privacy_settings(&settings))
            {
                Ok(p) => RpcResponse::ok(req_id, serde_json::to_value(p).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("privacy set error: {e}")),
            }
        }
        "privacy.redact" => {
            let text = req.params.get("text").and_then(|v| v.as_str()).unwrap_or("");
            RpcResponse::ok(req_id, serde_json::to_value(redact_secrets(text)).unwrap_or(Value::Null))
        }
        "privacy.upload_gate" => {
            let planned = req
                .params
                .get("planned_tokens")
                .and_then(|v| v.as_u64())
                .unwrap_or(0) as usize;
            match IndexStore::open(config.db_path()).and_then(|s| s.check_upload_allowed(planned)) {
                Ok(g) => RpcResponse::ok(req_id, serde_json::to_value(g).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("upload gate error: {e}")),
            }
        }
        "provider.models" => {
            let endpoint = req.params.get("endpoint").and_then(|v| v.as_str());
            let probe = probe_ollama_models(endpoint);
            RpcResponse::ok(req_id, serde_json::to_value(probe).unwrap_or(Value::Null))
        }
        "provider.execute" => {
            let exec_req: ProviderExecuteRequest = match serde_json::from_value(req.params) {
                Ok(r) => r,
                Err(e) => {
                    return RpcResponse::err(req_id, -32602, format!("invalid provider params: {e}"));
                }
            };
            let store = match IndexStore::open(config.db_path()) {
                Ok(s) => s,
                Err(e) => {
                    return RpcResponse::err(req_id, -32000, format!("store error: {e}"));
                }
            };
            match execute_provider_request(&store, config.local_only, &exec_req) {
                Ok(res) => RpcResponse::ok(req_id, serde_json::to_value(res).unwrap_or(Value::Null)),
                Err(ProviderError::PrivacyBlocked(msg)) => RpcResponse::err(req_id, -32010, msg),
                Err(ProviderError::BudgetExceeded(msg)) => RpcResponse::err(req_id, -32011, msg),
                Err(e) => RpcResponse::err(req_id, -32000, format!("provider error: {e}")),
            }
        }
        "intel.explain" => {
            let target = req.params.get("target").and_then(|v| v.as_str()).unwrap_or("");
            match IndexStore::open(config.db_path())
                .and_then(|s| s.explain_symbol(&config.workspace_root, target))
            {
                Ok(exp) => RpcResponse::ok(req_id, serde_json::to_value(exp).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("explain error: {e}")),
            }
        }
        "intel.impact" => {
            let files: Vec<String> = req
                .params
                .get("files")
                .and_then(|v| serde_json::from_value(v.clone()).ok())
                .unwrap_or_default();
            match IndexStore::open(config.db_path()).and_then(|s| s.analyze_change_impact(&files)) {
                Ok(rep) => RpcResponse::ok(req_id, serde_json::to_value(rep).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("impact error: {e}")),
            }
        }
        "intel.rca" => {
            let symptom = req.params.get("symptom").and_then(|v| v.as_str()).unwrap_or("");
            match IndexStore::open(config.db_path())
                .and_then(|s| s.investigate_bug(&config.workspace_root, symptom))
            {
                Ok(rep) => RpcResponse::ok(req_id, serde_json::to_value(rep).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("rca error: {e}")),
            }
        }
        "intel.review" => {
            let files: Option<Vec<String>> = req
                .params
                .get("files")
                .and_then(|v| serde_json::from_value(v.clone()).ok());
            match IndexStore::open(config.db_path())
                .and_then(|s| s.review_and_drift_check(&config.workspace_root, files.as_deref()))
            {
                Ok(rep) => RpcResponse::ok(req_id, serde_json::to_value(rep).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("review error: {e}")),
            }
        }
        "intel.select_tests" => {
            let files: Vec<String> = req
                .params
                .get("files")
                .and_then(|v| serde_json::from_value(v.clone()).ok())
                .unwrap_or_default();
            match IndexStore::open(config.db_path()).and_then(|s| s.select_focused_tests(&files)) {
                Ok(plan) => RpcResponse::ok(req_id, serde_json::to_value(plan).unwrap_or(Value::Null)),
                Err(e) => RpcResponse::err(req_id, -32000, format!("select_tests error: {e}")),
            }
        }
        "intel.decompose" => {
            let goal = req.params.get("goal").and_then(|v| v.as_str()).unwrap_or("");
            RpcResponse::ok(req_id, serde_json::json!({ "steps": decompose_task(goal) }))
        }
        "intel.templates" => {
            RpcResponse::ok(req_id, serde_json::json!({ "templates": list_prompt_templates() }))
        }
        "intel.route" => {
            let kind = req.params.get("task_kind").and_then(|v| v.as_str()).unwrap_or("general");
            let comp = req.params.get("complexity").and_then(|v| v.as_str()).unwrap_or("M");
            match IndexStore::open(config.db_path()).and_then(|s| s.get_privacy_settings()) {
                Ok(priv_cfg) => {
                    let rec = recommend_model_route(kind, comp, &priv_cfg);
                    RpcResponse::ok(req_id, serde_json::to_value(rec).unwrap_or(Value::Null))
                }
                Err(e) => RpcResponse::err(req_id, -32000, format!("route error: {e}")),
            }
        }
        other => RpcResponse::err(req_id, -32601, format!("method not found: {other}")),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rejects_empty_workspace_root() {
        let err = CoreConfig::new(PathBuf::new(), true).unwrap_err();
        assert!(err.to_string().contains("cannot be empty"));
    }

    #[test]
    fn handles_health_ping_and_workspace_info() {
        let cfg = CoreConfig::new(PathBuf::from("/repo/demo"), true).expect("valid config");

        let ping = handle_rpc_line(r#"{"jsonrpc":"2.0","id":1,"method":"health.ping"}"#, &cfg);
        assert!(ping.error.is_none());
        let res = ping.result.expect("health result");
        assert_eq!(res["status"], "ok");
        assert_eq!(res["local_only"], true);
        assert_eq!(res["protocol_version"], PROTOCOL_VERSION);

        let info = handle_rpc_line(
            r#"{"jsonrpc":"2.0","id":"w1","method":"workspace.info"}"#,
            &cfg,
        );
        assert!(info.error.is_none());
        assert_eq!(info.result.expect("info")["workspace_root"], "/repo/demo");
    }

    #[test]
    fn handles_parse_version_and_missing_method_errors() {
        let cfg = CoreConfig::new(PathBuf::from("."), true).expect("valid config");

        let bad_json = handle_rpc_line("{bad", &cfg);
        assert_eq!(bad_json.error.expect("err").code, -32700);

        let bad_ver = handle_rpc_line(r#"{"jsonrpc":"1.0","id":2,"method":"health.ping"}"#, &cfg);
        assert_eq!(bad_ver.error.expect("err").code, -32600);

        let missing = handle_rpc_line(r#"{"jsonrpc":"2.0","id":3,"method":"nope"}"#, &cfg);
        assert_eq!(missing.error.expect("err").code, -32601);

        let dir = tempfile::TempDir::new().expect("tempdir");
        std::fs::write(dir.path().join("sample.rs"), "pub fn a() {}\npub fn b() {}\n").unwrap();
        let wcfg = CoreConfig::new(dir.path().to_path_buf(), true).unwrap();
        let read_ok = handle_rpc_line(
            r#"{"jsonrpc":"2.0","id":4,"method":"workspace.read_file","params":{"rel_path":"sample.rs","start_line":1,"max_lines":10}}"#,
            &wcfg,
        );
        assert!(read_ok.error.is_none());
        assert_eq!(read_ok.result.unwrap()["total_lines"], 2);

        let traversal = handle_rpc_line(
            r#"{"jsonrpc":"2.0","id":5,"method":"workspace.read_file","params":{"rel_path":"../Cargo.toml"}}"#,
            &wcfg,
        );
        assert!(traversal.error.is_some());
    }
}
