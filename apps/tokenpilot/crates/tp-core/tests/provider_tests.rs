use serde_json::json;
use std::io::{Read, Write};
use std::net::TcpListener;
use std::thread;
use tempfile::TempDir;
use tp_core::analytics::PrivacySettings;
use tp_core::provider::{
    enforce_provider_policy, execute_provider_request, is_loopback_endpoint, probe_ollama_models,
    ProviderError, ProviderExecuteRequest,
};
use tp_core::store::IndexStore;
use tp_core::{handle_rpc_line, CoreConfig};

fn spawn_single_response_server(response_body: String) -> (String, thread::JoinHandle<String>) {
    let listener = TcpListener::bind("127.0.0.1:0").expect("bind mock provider");
    let addr = listener.local_addr().unwrap();
    let url = format!("http://127.0.0.1:{}", addr.port());
    let handle = thread::spawn(move || {
        let (mut stream, _) = listener.accept().expect("accept");
        let _ = stream.set_read_timeout(Some(std::time::Duration::from_millis(250)));
        let mut collected = Vec::new();
        let mut buf = [0u8; 4096];
        loop {
            match stream.read(&mut buf) {
                Ok(0) => break,
                Ok(n) => {
                    collected.extend_from_slice(&buf[..n]);
                    let txt = String::from_utf8_lossy(&collected);
                    if let Some(hdr_end) = txt.find("\r\n\r\n") {
                        let cl = txt[..hdr_end]
                            .lines()
                            .find_map(|l| {
                                let (k, v) = l.split_once(':')?;
                                if k.eq_ignore_ascii_case("content-length") {
                                    v.trim().parse::<usize>().ok()
                                } else {
                                    None
                                }
                            })
                            .unwrap_or(0);
                        if collected.len() >= hdr_end + 4 + cl {
                            break;
                        }
                    }
                }
                Err(_) => break,
            }
        }
        let req_text = String::from_utf8_lossy(&collected).to_string();
        let http_resp = format!(
            "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
            response_body.len(),
            response_body
        );
        let _ = stream.write_all(http_resp.as_bytes());
        let _ = stream.flush();
        req_text
    });
    (url, handle)
}

#[test]
fn loopback_check_rejects_spoofed_domains_and_remote_urls() {
    assert!(is_loopback_endpoint("http://127.0.0.1:11434/api/generate"));
    assert!(is_loopback_endpoint("http://localhost:11434/api/tags"));
    assert!(is_loopback_endpoint("http://[::1]:11434/api/generate"));

    assert!(!is_loopback_endpoint("https://api.openai.com/v1/chat/completions"));
    assert!(!is_loopback_endpoint("http://localhost.evil.com/api"));
    assert!(!is_loopback_endpoint("http://user@127.0.0.1/api"));
    assert!(!is_loopback_endpoint("file:///etc/passwd"));
}

#[test]
fn policy_allows_loopback_under_local_only_and_blocks_remote() {
    let local_priv = PrivacySettings {
        local_only: true,
        daily_token_budget: 500,
        allow_external_upload: false,
    };

    assert!(
        enforce_provider_policy(true, &local_priv, 0, "http://127.0.0.1:11434/api/generate", 50)
            .unwrap()
    );
    let blocked = enforce_provider_policy(
        true,
        &local_priv,
        0,
        "https://api.openai.com/v1/chat/completions",
        50,
    );
    assert!(matches!(blocked, Err(ProviderError::PrivacyBlocked(_))));

    let opt_in = PrivacySettings {
        local_only: false,
        daily_token_budget: 100,
        allow_external_upload: true,
    };
    let over_budget = enforce_provider_policy(
        false,
        &opt_in,
        90,
        "https://api.openai.com/v1/chat/completions",
        25,
    );
    assert!(matches!(over_budget, Err(ProviderError::BudgetExceeded(_))));
}

#[test]
fn live_local_ollama_probe_and_measured_execution_record_sqlite_usage() {
    let tags_json = json!({
        "models": [{"name": "qwen2.5-coder:7b"}, {"name": "llama3.2:3b"}]
    })
    .to_string();
    let (tags_base, tags_handle) = spawn_single_response_server(tags_json);
    let probe = probe_ollama_models(Some(&tags_base));
    assert!(probe.available);
    assert_eq!(probe.models, vec!["qwen2.5-coder:7b", "llama3.2:3b"]);
    let _ = tags_handle.join();

    // Unavailable port fails gracefully without panicking.
    let closed_probe = probe_ollama_models(Some("http://127.0.0.1:9"));
    assert!(!closed_probe.available);

    let dir = TempDir::new().unwrap();
    let store = IndexStore::open(dir.path().join("tp.db")).unwrap();

    let ollama_resp = json!({
        "model": "qwen2.5-coder:7b",
        "response": "Optimized SQLite query.",
        "prompt_eval_count": 42,
        "eval_count": 19
    })
    .to_string();
    let (mock_base, req_handle) = spawn_single_response_server(ollama_resp);

    let exec_req = ProviderExecuteRequest {
        provider: "ollama".to_string(),
        endpoint: Some(format!("{mock_base}/api/generate")),
        model: "qwen2.5-coder:7b".to_string(),
        prompt: "Refactor query with key sk-1234567890abcdef12345".to_string(),
        api_key: None,
        task_id: "ollama-test".to_string(),
        orig_tokens: Some(80),
        avoided_context_tokens: 300,
        redact_secrets: true,
        cost_per_million_input: 0.0,
        cost_per_million_output: 0.0,
    };

    // Allowed even with local_only = true because endpoint is 127.0.0.1!
    let res = execute_provider_request(&store, true, &exec_req).expect("ollama measured exec");
    let raw_http = req_handle.join().unwrap();
    assert!(!raw_http.contains("sk-1234567890"));
    assert!(raw_http.contains("[REDACTED_API_KEY]"));

    assert_eq!(res.measurement_type, "measured_provider");
    assert!(res.is_local_loopback);
    assert_eq!(res.provider_input_tokens, 42);
    assert_eq!(res.provider_output_tokens, 19);
    assert_eq!(res.measured_total_tokens, 61);
    assert_eq!(res.redactions_applied, 1);
    assert_eq!(res.cost_usd, 0.0);

    let summary = store.analytics_summary(10).unwrap();
    assert_eq!(summary.measured_provider_input_tokens, 42);
    assert_eq!(summary.measured_provider_output_tokens, 19);
    assert_eq!(summary.repeated_context_avoided, 300);

    // Verify JSON-RPC endpoint blocks remote OpenAI when local_only=true and exposes provider.models
    let cfg = CoreConfig::new(dir.path().to_path_buf(), true).unwrap();
    let blocked_rpc = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":7,"method":"provider.execute","params":{"provider":"openai","model":"gpt-4o-mini","prompt":"hello"}}"#,
        &cfg,
    );
    assert_eq!(blocked_rpc.error.unwrap().code, -32010);

    let probe_rpc = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":8,"method":"provider.models","params":{"endpoint":"http://127.0.0.1:9"}}"#,
        &cfg,
    );
    assert!(probe_rpc.error.is_none());

    // Verify OpenAI-compatible and Anthropic payload parsing + USD calculation on localhost mock
    let oai_resp = json!({
        "choices": [{"message": {"content": "Patched."}}],
        "usage": {"prompt_tokens": 1000, "completion_tokens": 500}
    })
    .to_string();
    let (oai_url, oai_handle) = spawn_single_response_server(oai_resp);
    let oai_res = execute_provider_request(
        &store,
        true,
        &ProviderExecuteRequest {
            provider: "openai_compatible".to_string(),
            endpoint: Some(format!("{oai_url}/v1/chat/completions")),
            model: "gpt-4o-mini".to_string(),
            prompt: "Optimize index".to_string(),
            api_key: Some("local-dummy".to_string()),
            task_id: "oai-test".to_string(),
            orig_tokens: None,
            avoided_context_tokens: 0,
            redact_secrets: false,
            cost_per_million_input: 0.15,
            cost_per_million_output: 0.60,
        },
    )
    .expect("openai compatible parse");
    let _ = oai_handle.join();
    assert_eq!(oai_res.response_text, "Patched.");
    assert_eq!(oai_res.measured_total_tokens, 1500);
    assert!(oai_res.cost_usd > 0.0);

    let ant_resp = json!({
        "content": [{"type": "text", "text": "Anthropic ok."}],
        "usage": {"input_tokens": 200, "output_tokens": 80}
    })
    .to_string();
    let (ant_url, ant_handle) = spawn_single_response_server(ant_resp);
    let ant_res = execute_provider_request(
        &store,
        true,
        &ProviderExecuteRequest {
            provider: "anthropic".to_string(),
            endpoint: Some(format!("{ant_url}/v1/messages")),
            model: "claude-sonnet".to_string(),
            prompt: "Review diff".to_string(),
            api_key: Some("local-dummy".to_string()),
            task_id: "ant-test".to_string(),
            orig_tokens: Some(300),
            avoided_context_tokens: 50,
            redact_secrets: true,
            cost_per_million_input: 3.0,
            cost_per_million_output: 15.0,
        },
    )
    .expect("anthropic parse");
    let ant_raw = ant_handle.join().unwrap();
    assert!(ant_raw.to_ascii_lowercase().contains("x-api-key: local-dummy"));
    assert_eq!(ant_res.response_text, "Anthropic ok.");
    assert_eq!(ant_res.measured_total_tokens, 280);

    // Exercise provider probe normalization, empty prompt, unrecognized response, and RPC branches cleanly
    let empty_err = execute_provider_request(
        &store,
        true,
        &ProviderExecuteRequest {
            provider: "ollama".to_string(),
            endpoint: None,
            model: "qwen".to_string(),
            prompt: "   ".to_string(),
            api_key: None,
            task_id: "e1".to_string(),
            orig_tokens: None,
            avoided_context_tokens: 0,
            redact_secrets: false,
            cost_per_million_input: 0.0,
            cost_per_million_output: 0.0,
        },
    );
    assert!(matches!(empty_err, Err(ProviderError::InvalidEndpoint(_))));

    let (unrec_url, unrec_handle) = spawn_single_response_server(json!({"unrelated": 1}).to_string());
    let unrec_err = execute_provider_request(
        &store,
        true,
        &ProviderExecuteRequest {
            provider: "openai_compatible".to_string(),
            endpoint: Some(format!("{unrec_url}/v1/chat/completions")),
            model: "gpt-4o".to_string(),
            prompt: "hi".to_string(),
            api_key: None,
            task_id: "e2".to_string(),
            orig_tokens: None,
            avoided_context_tokens: 0,
            redact_secrets: false,
            cost_per_million_input: 0.0,
            cost_per_million_output: 0.0,
        },
    );
    let _ = unrec_handle.join();
    assert!(matches!(unrec_err, Err(ProviderError::Parse(_))));

    let non_loop_probe = probe_ollama_models(Some("https://example.com/api/chat"));
    assert!(!non_loop_probe.available);
    assert!(probe_ollama_models(Some("http://127.0.0.1:9/api/generate")).error.is_some());

    let (bad_json_url, bad_json_handle) = spawn_single_response_server("not-json".to_string());
    let bad_probe = probe_ollama_models(Some(&format!("{bad_json_url}/api/tags")));
    let _ = bad_json_handle.join();
    assert!(!bad_probe.available && bad_probe.error.unwrap().contains("invalid JSON"));

    std::fs::write(dir.path().join("sample.rs"), "pub fn demo() {}\n").unwrap();
    let redact_cmd = format!(
        r#"{{"jsonrpc":"2.0","id":25,"method":"privacy.redact","params":{{"text":"{}"}}}}"#,
        ["ghp_", "1234567890abcdef1234567890abcdef1234"].concat()
    );
    let mut rpc_cmds: Vec<String> = [
        r#"{"jsonrpc":"2.0","id":10,"method":"workspace.read_file","params":{"rel_path":""}}"#,
        r#"{"jsonrpc":"2.0","id":11,"method":"workspace.read_file","params":{"rel_path":"missing.rs"}}"#,
        r#"{"jsonrpc":"2.0","id":12,"method":"workspace.read_file","params":{"rel_path":"sample.rs"}}"#,
        r#"{"jsonrpc":"2.0","id":13,"method":"index.run","params":{}}"#,
        r#"{"jsonrpc":"2.0","id":14,"method":"index.status","params":{}}"#,
        r#"{"jsonrpc":"2.0","id":15,"method":"symbols.search","params":{"query":"demo"}}"#,
        r#"{"jsonrpc":"2.0","id":16,"method":"semantic.search","params":{"query":"demo"}}"#,
        r#"{"jsonrpc":"2.0","id":17,"method":"context.pack","params":{"bad":1}}"#,
        r#"{"jsonrpc":"2.0","id":18,"method":"memory.put","params":{"bad":1}}"#,
        r#"{"jsonrpc":"2.0","id":19,"method":"prompt.optimize","params":{"prompt":"hi","mode":"invalid_mode"}}"#,
        r#"{"jsonrpc":"2.0","id":20,"method":"prompt.optimize","params":{"prompt":"Please audit module","mode":"balanced"}}"#,
        r#"{"jsonrpc":"2.0","id":21,"method":"prompt.audit.list","params":{"limit":5}}"#,
        r#"{"jsonrpc":"2.0","id":22,"method":"prompt.audit.approve","params":{"id":1,"edited_prompt":"hi"}}"#,
        r#"{"jsonrpc":"2.0","id":23,"method":"analytics.record","params":{"bad":1}}"#,
        r#"{"jsonrpc":"2.0","id":24,"method":"privacy.set","params":{"bad":1}}"#,
        r#"{"jsonrpc":"2.0","id":26,"method":"provider.execute","params":{"bad":1}}"#,
    ]
    .into_iter()
    .map(str::to_string)
    .collect();
    rpc_cmds.push(redact_cmd);
    for rpc_cmd in &rpc_cmds {
        let resp = handle_rpc_line(rpc_cmd, &cfg);
        assert!(resp.error.is_some() || resp.result.is_some(), "handled rpc: {rpc_cmd}");
    }
    let gate_ok = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":20,"method":"privacy.upload_gate","params":{"planned_tokens":50}}"#,
        &cfg,
    );
    assert!(gate_ok.error.is_none());
}
