//! Native stdio MCP (Model Context Protocol) server wrapping TokenPilot core JSON-RPC.

use serde_json::{json, Value};
use std::io::{self, BufRead, Write};
use tp_core::{handle_rpc_line, CoreConfig, CORE_VERSION};

fn tool_definitions() -> Value {
    json!([
        {"name": "tp_health", "description": "Check local TokenPilot Rust core health, protocol version, and privacy mode.", "inputSchema": {"type": "object", "properties": {}, "additionalProperties": false}},
        {"name": "tp_search", "description": "Search indexed AST symbols via SQLite FTS5 BM25 ranking.", "inputSchema": {"type": "object", "required": ["query"], "properties": {"query": {"type": "string"}, "limit": {"type": "number"}}}},
        {"name": "tp_graph", "description": "Export Project Knowledge Graph nodes, dependency edges, and summary stats.", "inputSchema": {"type": "object", "properties": {"filter_prefix": {"type": "string"}, "include_calls": {"type": "boolean"}}}},
        {"name": "tp_trace", "description": "Trace a requirement ID across docs, implementation files, symbols, and tests.", "inputSchema": {"type": "object", "required": ["requirement_id"], "properties": {"requirement_id": {"type": "string"}}}},
        {"name": "tp_context_pack", "description": "Build a deduplicated, freshness-verified AST+TF-IDF+Graph context pack within a token budget (call before full-file reads to save tokens).", "inputSchema": {"type": "object", "required": ["query"], "properties": {"query": {"type": "string"}, "token_budget": {"type": "number"}, "max_items": {"type": "number"}}}},
        {"name": "tp_memory_put", "description": "Persist architecture, invariant, or bug memory linked to source files.", "inputSchema": {"type": "object", "required": ["category", "key", "content"], "properties": {"category": {"type": "string"}, "key": {"type": "string"}, "content": {"type": "string"}, "source_refs": {"type": "array", "items": {"type": "string"}}}}},
        {"name": "tp_memory_list", "description": "List stored project memories with SHA-256 source freshness checks.", "inputSchema": {"type": "object", "properties": {"category": {"type": "string"}}}},
        {"name": "tp_optimize_prompt", "description": "Extract structured requirements and deterministically compress conversational filler while guarding literal retention.", "inputSchema": {"type": "object", "required": ["prompt"], "properties": {"prompt": {"type": "string"}, "mode": {"type": "string", "enum": ["conservative", "balanced", "aggressive"]}, "model": {"type": "string"}}}},
        {"name": "tp_explain", "description": "Explain a symbol or module with callers, callees, and grounded source citations.", "inputSchema": {"type": "object", "required": ["target"], "properties": {"target": {"type": "string"}}}},
        {"name": "tp_impact", "description": "Analyze reverse-dependency blast radius and impacted requirements/tests for edited files.", "inputSchema": {"type": "object", "required": ["files"], "properties": {"files": {"type": "array", "items": {"type": "string"}}}}},
        {"name": "tp_rca", "description": "Run structured Root Cause Analysis across symbols, git changes, and issue memory.", "inputSchema": {"type": "object", "required": ["symptom"], "properties": {"symptom": {"type": "string"}, "stack_hint": {"type": "string"}}}},
        {"name": "tp_review", "description": "Run local architecture-drift, safety-sink, and refactor readiness checks.", "inputSchema": {"type": "object", "properties": {"path_prefix": {"type": "string"}}}},
        {"name": "tp_select_tests", "description": "Select minimal affected test files for edited paths using dependency graph reachability.", "inputSchema": {"type": "object", "required": ["files"], "properties": {"files": {"type": "array", "items": {"type": "string"}}}}},
        {"name": "tp_decompose", "description": "Decompose an engineering goal into compact subphase prompts with token ceilings.", "inputSchema": {"type": "object", "required": ["goal"], "properties": {"goal": {"type": "string"}}}},
        {"name": "tp_templates", "description": "List reusable structured prompt templates for RCA, blast-radius review, implementation, and security.", "inputSchema": {"type": "object", "properties": {}, "additionalProperties": false}},
        {"name": "tp_route_model", "description": "Recommend local Ollama vs. cloud model routing based on task kind, complexity, and privacy settings.", "inputSchema": {"type": "object", "properties": {"task_kind": {"type": "string"}, "complexity": {"type": "string", "enum": ["S", "M", "L", "XL"]}}}}
    ])
}

fn tool_to_rpc(name: &str) -> Option<&'static str> {
    match name {
        "tp_health" => Some("health.ping"),
        "tp_search" => Some("symbols.search"),
        "tp_graph" => Some("graph.export"),
        "tp_trace" => Some("graph.trace"),
        "tp_context_pack" => Some("context.pack"),
        "tp_memory_put" => Some("memory.put"),
        "tp_memory_list" => Some("memory.list"),
        "tp_optimize_prompt" => Some("prompt.optimize"),
        "tp_explain" => Some("intel.explain"),
        "tp_impact" => Some("intel.impact"),
        "tp_rca" => Some("intel.rca"),
        "tp_review" => Some("intel.review"),
        "tp_select_tests" => Some("intel.select_tests"),
        "tp_decompose" => Some("intel.decompose"),
        "tp_templates" => Some("intel.templates"),
        "tp_route_model" => Some("intel.route"),
        _ => None,
    }
}

fn rpc_err(id: Value, code: i64, message: impl Into<String>) -> Value {
    json!({"jsonrpc": "2.0", "id": id, "error": {"code": code, "message": message.into()}})
}

/// Process one MCP JSON-RPC line; returns `None` for notifications (requests without an `id`).
pub fn handle_mcp_line(line: &str, cfg: &CoreConfig) -> Option<Value> {
    let req: Value = match serde_json::from_str(line) {
        Ok(v) => v,
        Err(e) => return Some(rpc_err(Value::Null, -32700, format!("Parse error: {e}"))),
    };
    let id_opt = req.get("id").cloned().filter(|v| !v.is_null());
    let method = req.get("method").and_then(|v| v.as_str()).unwrap_or("");
    if id_opt.is_none() && method.starts_with("notifications/") {
        return None;
    }
    let id = id_opt.unwrap_or(Value::Null);
    if req.get("jsonrpc").and_then(|v| v.as_str()) != Some("2.0") {
        return Some(rpc_err(id, -32600, "Invalid JSON-RPC version"));
    }

    let response = match method {
        "initialize" => json!({
            "jsonrpc": "2.0",
            "id": id,
            "result": {
                "protocolVersion": "2024-11-05",
                "serverInfo": {"name": "tokenpilot-mcp", "version": CORE_VERSION},
                "capabilities": {"tools": {}}
            }
        }),
        "ping" => json!({"jsonrpc": "2.0", "id": id, "result": {}}),
        "tools/list" => json!({"jsonrpc": "2.0", "id": id, "result": {"tools": tool_definitions()}}),
        "tools/call" => {
            let params = req.get("params").and_then(|v| v.as_object());
            let name = params
                .and_then(|p| p.get("name"))
                .and_then(|v| v.as_str())
                .unwrap_or("");
            let Some(rpc_method) = tool_to_rpc(name) else {
                return Some(rpc_err(id, -32601, format!("Unknown tool: {name}")));
            };
            let args = params
                .and_then(|p| p.get("arguments"))
                .cloned()
                .unwrap_or_else(|| json!({}));
            let core_req = json!({
                "jsonrpc": "2.0",
                "id": 1,
                "method": rpc_method,
                "params": args
            });
            let core_resp = handle_rpc_line(&core_req.to_string(), cfg);
            if let Some(err) = core_resp.error {
                json!({
                    "jsonrpc": "2.0",
                    "id": id,
                    "result": {
                        "isError": true,
                        "content": [{"type": "text", "text": format!("RPC {}: {}", err.code, err.message)}]
                    }
                })
            } else {
                let text = serde_json::to_string_pretty(&core_resp.result.unwrap_or(Value::Null))
                    .unwrap_or_else(|_| "null".to_string());
                json!({
                    "jsonrpc": "2.0",
                    "id": id,
                    "result": {
                        "content": [{"type": "text", "text": text}]
                    }
                })
            }
        }
        other => rpc_err(id, -32601, format!("Method not found: {other}")),
    };
    Some(response)
}

/// Serve newline-delimited MCP JSON-RPC requests until EOF.
pub fn run_mcp_stdio<R: BufRead, W: Write>(reader: R, mut writer: W, cfg: &CoreConfig) -> io::Result<()> {
    for line_res in reader.lines() {
        let line = line_res?;
        let trimmed = line.trim();
        if trimmed.is_empty() {
            continue;
        }
        if let Some(resp) = handle_mcp_line(trimmed, cfg) {
            writeln!(writer, "{resp}")?;
            writer.flush()?;
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::Cursor;

    #[test]
    fn mcp_stdio_handles_initialize_tools_list_and_calls() {
        let dir = tempfile::tempdir().expect("tmp");
        std::fs::write(dir.path().join("lib.rs"), "pub fn compute_tokens() -> usize { 42 }\n").expect("write");
        let cfg = CoreConfig::new(dir.path().to_path_buf(), true).expect("cfg");

        let idx_resp = handle_rpc_line(r#"{"jsonrpc":"2.0","id":1,"method":"index.run","params":{}}"#, &cfg);
        assert!(idx_resp.error.is_none());

        let input = Cursor::new(concat!(
            r#"{"jsonrpc":"2.0","id":1,"method":"initialize"}"#, "\n",
            r#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#, "\n",
            r#"{"jsonrpc":"2.0","id":2,"method":"ping"}"#, "\n",
            r#"{"jsonrpc":"2.0","id":3,"method":"tools/list"}"#, "\n",
            r#"{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"tp_health","arguments":{}}}"#, "\n",
            r#"{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"tp_context_pack","arguments":{"query":"compute_tokens","token_budget":500}}}"#, "\n",
            r#"{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"missing_tool"}}"#, "\n",
            r#"{"jsonrpc":"1.0","id":7,"method":"ping"}"#, "\n",
            "not-json\n",
        ));
        let mut out = Vec::new();
        run_mcp_stdio(input, &mut out, &cfg).expect("mcp stdio ok");
        let lines: Vec<Value> = String::from_utf8(out)
            .expect("utf8")
            .lines()
            .map(|l| serde_json::from_str(l).expect("json"))
            .collect();
        // Notification yields no output line => 8 responses total.
        assert_eq!(lines.len(), 8);
        assert_eq!(lines[0]["result"]["serverInfo"]["name"], "tokenpilot-mcp");
        assert_eq!(lines[2]["result"]["tools"].as_array().expect("arr").len(), 16);
        assert!(lines[3]["result"]["content"][0]["text"].as_str().expect("txt").contains(CORE_VERSION));
        assert!(lines[4]["result"]["content"][0]["text"].as_str().expect("txt").contains("compute_tokens"));
        assert_eq!(lines[5]["error"]["code"], -32601);
        assert_eq!(lines[6]["error"]["code"], -32600);
        assert_eq!(lines[7]["error"]["code"], -32700);
    }

    #[test]
    fn tool_to_rpc_maps_all_sixteen_tools() {
        for name in [
            "tp_health", "tp_search", "tp_graph", "tp_trace", "tp_context_pack",
            "tp_memory_put", "tp_memory_list", "tp_optimize_prompt", "tp_explain",
            "tp_impact", "tp_rca", "tp_review", "tp_select_tests", "tp_decompose",
            "tp_templates", "tp_route_model",
        ] {
            assert!(tool_to_rpc(name).is_some(), "missing map for {name}");
        }
        assert!(tool_to_rpc("unknown").is_none());
    }
}
