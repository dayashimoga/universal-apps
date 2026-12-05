//! Retention benchmarks, tokenizer verification, compression modes, and prompt_audit SQLite tests.

use std::path::PathBuf;
use tempfile::TempDir;
use tp_core::prompt::{extract_prompt_spec, optimize_prompt, verify_retention, CompressionMode};
use tp_core::store::IndexStore;
use tp_core::tokenizer::count_tokens;
use tp_core::{handle_rpc_line, CoreConfig};

#[test]
fn tokenizer_counts_exact_and_calibrated_bpe() {
    let o200k = count_tokens("Build a Rust SQLite FTS5 engine with >90% test coverage.", "gpt-4o");
    assert_eq!(o200k.encoding, "o200k_base");
    assert_eq!(o200k.measurement_kind, "exact_bpe");
    assert!(o200k.tokens >= 10 && o200k.tokens <= 25);

    let cl100k = count_tokens("Hello world", "gpt-4");
    assert_eq!(cl100k.encoding, "cl100k_base");
    assert_eq!(cl100k.measurement_kind, "exact_bpe");

    let calibrated = count_tokens("Hello world", "claude-sonnet");
    assert_eq!(calibrated.encoding, "cl100k_base");
    assert_eq!(calibrated.measurement_kind, "calibrated_bpe");
}

#[test]
fn retention_benchmark_across_modes_preserves_mandatory_details() {
    let verbose_prompt = r#"
Please could you kindly implement a local-first repository indexer using Rust and SQLite.
I would really appreciate it if you could make sure that you preserve `handle_rpc_line` intact.
It is very important to note that you must achieve >90% test coverage and target 60 FPS rendering.
In order to stay secure, never commit secrets or upload project source without explicit authorization.
For the purpose of reproducibility, verify all tests pass after the final edit.
For the purpose of reproducibility, verify all tests pass after the final edit.

```rust
pub fn keep_exact_example() -> i32 { 42 }
```
"#;

    let spec = extract_prompt_spec(verbose_prompt);
    assert!(!spec.exclusions.is_empty());
    assert!(!spec.acceptance_criteria.is_empty());
    assert!(!spec.decisions.is_empty());
    assert!(spec.preserved_literals.iter().any(|l| l.contains("`handle_rpc_line`")));
    assert!(spec.preserved_literals.iter().any(|l| l.contains(">90%")));
    assert!(spec.preserved_literals.iter().any(|l| l.contains("keep_exact_example")));

    for mode in [
        CompressionMode::Conservative,
        CompressionMode::Balanced,
        CompressionMode::Aggressive,
    ] {
        let res = optimize_prompt(verbose_prompt, mode, "gpt-4o");
        assert!(res.retention.passed, "mode {:?} failed retention", mode);
        assert_eq!(res.retention.retention_score, 1.0);
        assert!(res.saved_tokens > 0, "expected positive savings for {:?}", mode);
        assert!(res.optimized_tokens < res.original_tokens);
        assert!(res.optimized_prompt.contains("`handle_rpc_line`"));
        assert!(res.optimized_prompt.contains("never commit secrets"));
        assert!(res.optimized_prompt.contains("pub fn keep_exact_example() -> i32 { 42 }"));
    }
}

#[test]
fn safe_fallback_protects_against_dropped_details_or_non_reducing_edits() {
    let short_prompt = "Fix `foo` without breaking 100% tests.";
    let spec = extract_prompt_spec(short_prompt);
    // Simulate a bad compressed candidate missing preserved literal `foo`
    let bad_check = verify_retention(&spec, "Fix bar.");
    assert!(!bad_check.passed);
    assert!(bad_check.retention_score < 1.0);
    assert!(!bad_check.warnings.is_empty());

    // Non-verbose prompt keeps original without inflating tokens
    let res = optimize_prompt(short_prompt, CompressionMode::Conservative, "gpt-4o");
    assert!(res.optimized_tokens <= res.original_tokens);
    assert!(res.optimized_prompt.contains("`foo`"));
}

#[test]
fn rpc_and_sqlite_prompt_audit_roundtrip() {
    let dir = TempDir::new().expect("tempdir");
    let cfg = CoreConfig::new(PathBuf::from(dir.path()), true).expect("cfg");

    let opt = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":1,"method":"prompt.optimize","params":{"prompt":"Please could you kindly ensure tests pass in order to verify `tp_core`.","mode":"balanced","model":"gpt-4o"}}"#,
        &cfg,
    );
    assert!(opt.error.is_none());
    let val = opt.result.unwrap();
    let audit_id = val["audit_id"].as_i64().expect("audit_id");
    assert!(val["saved_tokens"].as_u64().unwrap() > 0);

    let ext = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":2,"method":"prompt.extract","params":{"prompt":"Never leak secrets. Verify >90% coverage."}}"#,
        &cfg,
    );
    assert!(!ext.result.unwrap()["exclusions"].as_array().unwrap().is_empty());

    let list1 = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":3,"method":"prompt.audit.list","params":{"limit":10}}"#,
        &cfg,
    );
    let entries1 = list1.result.unwrap()["entries"].as_array().unwrap().clone();
    assert_eq!(entries1.len(), 1);
    assert_eq!(entries1[0]["approved"], false);

    let approve = handle_rpc_line(
        &format!(
            r#"{{"jsonrpc":"2.0","id":4,"method":"prompt.audit.approve","params":{{"id":{audit_id},"edited_prompt":"Ensure tests pass to verify `tp_core`."}}}}"#
        ),
        &cfg,
    );
    assert_eq!(approve.result.unwrap()["approved"], true);

    let store = IndexStore::open(cfg.db_path()).expect("open");
    let entries2 = store.list_prompt_audits(5).expect("list");
    assert!(entries2[0].approved);
    assert_eq!(entries2[0].opt_prompt, "Ensure tests pass to verify `tp_core`.");
}

#[test]
fn optimizes_unstructured_conversational_runon_prompts_with_grammar_and_savings() {
    let messy = "this is how the calendar, tokenpilot apps and road rush game app look like. I feed the apps are half cooked and features and functionalities are still missing and design and look and feel is still not visually rich and in game cars dont look like realistic cars or road/track dont realistic and environments and materials dont look realistic etc. and movement/animation/transition and micro details are missing in the game. Also tokenpilot is to save tokens for ai development in all aspects before submitting prompt and while refactoring, code development, code review etc. and create a project graph/map of code repo for ai to save tokens etc., but thats still lacking in major part";

    let bal = optimize_prompt(messy, CompressionMode::Balanced, "gemini-pro");
    assert!(!bal.fallback_applied);
    assert!(bal.saved_tokens > 0, "expected token savings on messy prompt");
    assert!(bal.optimized_prompt.contains("- "), "expected structured bullets");
    assert!(!bal.optimized_prompt.contains("etc."), "expected filler stripped");
    assert!(!bal.optimized_prompt.contains("dont "), "expected grammar cleanup");

    let agg = optimize_prompt(messy, CompressionMode::Aggressive, "gpt-4o");
    assert!(!agg.fallback_applied);
    assert!(agg.optimized_tokens < bal.optimized_tokens || agg.saved_tokens >= 20);
}
