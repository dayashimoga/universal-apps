//! Tests for analytics, measured-vs-estimated separation, budget caps, privacy upload gate, and secret redaction.

use std::path::PathBuf;
use tempfile::TempDir;
use tp_core::analytics::{redact_secrets, PrivacySettings};
use tp_core::store::IndexStore;
use tp_core::{handle_rpc_line, CoreConfig};

#[test]
fn secret_redactor_masks_tokens_aws_keys_and_pem_headers() {
    let ghp_fake = format!("{}1234567890abcdefghij", "ghp_");
    let sk_fake = format!("{}1234567890abcdefghij", "sk-");
    let aws_fake = format!("{}1234567890ABCDEF", "AKIA");
    let dashes = "-".repeat(5);
    let pem_fake = format!(
        "{dashes}BEGIN RSA PRIVATE KEY{dashes}\nMIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQC\n{dashes}END RSA PRIVATE KEY{dashes}"
    );
    let sample = format!("gh={ghp_fake} openai={sk_fake} aws={aws_fake}\n{pem_fake}\n");

    let res = redact_secrets(&sample);
    assert_eq!(res.redactions_count, 4);
    assert!(!res.redacted_text.contains(&ghp_fake));
    assert!(!res.redacted_text.contains(&sk_fake));
    assert!(!res.redacted_text.contains(&aws_fake));
    assert!(!res.redacted_text.contains("MIIEvQIBADAN"));
    assert!(res.redacted_text.contains("[REDACTED_GITHUB_TOKEN]"));
    assert!(res.redacted_text.contains("[REDACTED_API_KEY]"));
    assert!(res.redacted_text.contains("[REDACTED_AWS_KEY]"));
    assert!(res.redacted_text.contains("[REDACTED_PRIVATE_KEY]"));
}

#[test]
fn analytics_separates_measured_from_estimated_and_enforces_privacy_and_budget() {
    let dir = TempDir::new().expect("tempdir");
    let cfg = CoreConfig::new(PathBuf::from(dir.path()), true).expect("cfg");

    // 1. Default local-only blocks upload
    let gate1 = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":1,"method":"privacy.upload_gate","params":{"planned_tokens":100}}"#,
        &cfg,
    );
    assert_eq!(gate1.result.unwrap()["allowed"], false);

    // 2. Record estimated local event & measured provider event
    let rec1 = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":2,"method":"analytics.record","params":{"task_id":"t1","model":"gpt-4o","measurement_type":"estimated_local","orig_tokens":200,"opt_tokens":120,"avoided_context_tokens":450}}"#,
        &cfg,
    );
    assert!(rec1.error.is_none());

    let rec2 = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":3,"method":"analytics.record","params":{"task_id":"t2","model":"claude-sonnet","measurement_type":"measured_provider","orig_tokens":300,"opt_tokens":210,"provider_input_tokens":210,"provider_output_tokens":90,"cost_usd":0.0045}}"#,
        &cfg,
    );
    assert!(rec2.error.is_none());

    let sum_res = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":4,"method":"analytics.summary","params":{"limit":10}}"#,
        &cfg,
    );
    let sum = sum_res.result.unwrap();
    assert_eq!(sum["total_events"], 2);
    assert_eq!(sum["estimated_saved_tokens"], 170);
    assert_eq!(sum["repeated_context_avoided"], 450);
    assert_eq!(sum["measured_provider_input_tokens"], 210);
    assert_eq!(sum["measured_provider_output_tokens"], 90);
    assert_eq!(sum["by_model"].as_array().unwrap().len(), 2);

    // 3. Opt-in external upload with tight budget -> blocks when planned_tokens exceeds budget
    let store = IndexStore::open(cfg.db_path()).expect("open");
    let updated = store
        .update_privacy_settings(&PrivacySettings {
            local_only: false,
            daily_token_budget: 500,
            allow_external_upload: true,
        })
        .expect("update privacy");
    assert!(!updated.local_only);
    assert!(updated.allow_external_upload);

    assert!(store.check_upload_allowed(100).unwrap().allowed);
    assert!(!store.check_upload_allowed(300).unwrap().allowed);
}
