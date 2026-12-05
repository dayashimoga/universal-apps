//! End-to-end CLI binary tests for `tokenpilot`.

use std::fs;
use std::process::Command;
use tempfile::TempDir;

#[test]
fn cli_binary_executes_version_help_health_index_status_and_search() {
    let bin = env!("CARGO_BIN_EXE_tokenpilot");
    let dir = TempDir::new().expect("tempdir");
    fs::write(dir.path().join("demo.rs"), "pub fn pilot_entry() -> i32 { 1 }\n").unwrap();

    let ver = Command::new(bin).arg("--version").output().expect("version");
    assert!(ver.status.success());
    assert!(String::from_utf8_lossy(&ver.stdout).contains("tokenpilot 0.1.0"));

    let help = Command::new(bin).arg("--help").output().expect("help");
    assert!(help.status.success());
    assert!(String::from_utf8_lossy(&help.stdout).contains("Usage: tokenpilot"));

    let ws = dir.path().to_string_lossy().into_owned();

    let health = Command::new(bin)
        .args(["health", "--workspace", &ws])
        .output()
        .expect("health");
    assert!(health.status.success());
    assert!(String::from_utf8_lossy(&health.stdout).contains(r#""status": "ok""#));

    let idx = Command::new(bin)
        .args(["index", "--workspace", &ws])
        .output()
        .expect("index");
    assert!(idx.status.success());
    assert!(String::from_utf8_lossy(&idx.stdout).contains(r#""files_indexed": 1"#));

    let status = Command::new(bin)
        .args(["status", "--workspace", &ws])
        .output()
        .expect("status");
    assert!(status.status.success());
    assert!(String::from_utf8_lossy(&status.stdout).contains(r#""files_total": 1"#));

    let search = Command::new(bin)
        .args(["search", "pilot_entry", "--workspace", &ws])
        .output()
        .expect("search");
    assert!(search.status.success());
    assert!(String::from_utf8_lossy(&search.stdout).contains("demo.rs"));

    let graph = Command::new(bin)
        .args(["graph", "--workspace", &ws])
        .output()
        .expect("graph");
    assert!(graph.status.success());
    assert!(String::from_utf8_lossy(&graph.stdout).contains("node_count"));

    let trace = Command::new(bin)
        .args(["trace", "TP-01", "--workspace", &ws])
        .output()
        .expect("trace");
    assert!(trace.status.success());
    assert!(String::from_utf8_lossy(&trace.stdout).contains("TP-01"));

    let ctx = Command::new(bin)
        .args(["context", "pilot_entry", "--budget", "500", "--workspace", &ws])
        .output()
        .expect("context");
    assert!(ctx.status.success());
    assert!(String::from_utf8_lossy(&ctx.stdout).contains("demo.rs"));

    let opt = Command::new(bin)
        .args([
            "optimize",
            "Please could you kindly verify `pilot_entry` in order to pass 100% tests.",
            "--mode",
            "balanced",
            "--model",
            "gpt-4o",
            "--workspace",
            &ws,
        ])
        .output()
        .expect("optimize");
    assert!(opt.status.success());
    assert!(String::from_utf8_lossy(&opt.stdout).contains("saved_tokens"));

    let audit = Command::new(bin)
        .args(["prompt-audit", "--workspace", &ws])
        .output()
        .expect("prompt-audit");
    assert!(audit.status.success());
    assert!(String::from_utf8_lossy(&audit.stdout).contains("balanced"));

    let analytics = Command::new(bin)
        .args(["analytics", "--workspace", &ws])
        .output()
        .expect("analytics");
    assert!(analytics.status.success());
    assert!(String::from_utf8_lossy(&analytics.stdout).contains("daily_token_budget"));

    let fake_tok = format!("{}1234567890abcdefghij", "ghp_");
    let redact = Command::new(bin)
        .args(["redact", &fake_tok])
        .output()
        .expect("redact");
    assert!(redact.status.success());
    assert!(String::from_utf8_lossy(&redact.stdout).contains("[REDACTED_GITHUB_TOKEN]"));

    let explain = Command::new(bin)
        .args(["explain", "pilot_entry", "--workspace", &ws])
        .output()
        .expect("explain");
    assert!(explain.status.success());
    assert!(String::from_utf8_lossy(&explain.stdout).contains("demo.rs"));

    let impact = Command::new(bin)
        .args(["impact", "demo.rs", "--workspace", &ws])
        .output()
        .expect("impact");
    assert!(impact.status.success());
    assert!(String::from_utf8_lossy(&impact.stdout).contains("risk_level"));

    let review = Command::new(bin)
        .args(["review", "--workspace", &ws])
        .output()
        .expect("review");
    assert!(review.status.success());
    assert!(String::from_utf8_lossy(&review.stdout).contains("files_scanned"));

    let sel = Command::new(bin)
        .args(["select-tests", "demo.rs", "--workspace", &ws])
        .output()
        .expect("select-tests");
    assert!(sel.status.success());
    assert!(String::from_utf8_lossy(&sel.stdout).contains("selected_tests"));

    fs::create_dir_all(dir.path().join(".git/hooks")).unwrap();
    let h_inst = Command::new(bin)
        .args(["hooks", "install", "--workspace", &ws])
        .output()
        .expect("hooks install");
    assert!(h_inst.status.success());
    assert!(String::from_utf8_lossy(&h_inst.stdout).contains(r#""post_commit_installed": true"#));

    let h_stat = Command::new(bin)
        .args(["hooks", "status", "--workspace", &ws])
        .output()
        .expect("hooks status");
    assert!(h_stat.status.success());
    assert!(String::from_utf8_lossy(&h_stat.stdout).contains(r#""post_checkout_installed": true"#));

    let h_uninst = Command::new(bin)
        .args(["hooks", "uninstall", "--workspace", &ws])
        .output()
        .expect("hooks uninstall");
    assert!(h_uninst.status.success());
    assert!(String::from_utf8_lossy(&h_uninst.stdout).contains(r#""post_commit_installed": false"#));

    let bad = Command::new(bin).arg("--bogus").output().expect("bad");
    assert!(!bad.status.success());
}
