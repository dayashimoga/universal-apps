//! Tests for code explanation, transitive change impact, RCA, drift/security review, focused tests & routing.

use std::fs;
use std::path::PathBuf;
use tempfile::TempDir;
use tp_core::store::IndexStore;
use tp_core::{handle_rpc_line, CoreConfig};

fn create_intel_workspace() -> TempDir {
    let dir = TempDir::new().expect("tempdir");
    let root = dir.path();
    fs::create_dir_all(root.join("src")).unwrap();
    fs::create_dir_all(root.join("tests")).unwrap();
    fs::create_dir_all(root.join("apps/tokenpilot/src")).unwrap();

    fs::write(
        root.join("src/core.ts"),
        "// Implements TP-07\nexport function computeScore(n: number): number {\n  return n + 1;\n}\n",
    )
    .unwrap();

    fs::write(
        root.join("src/service.ts"),
        "import { computeScore } from './core';\nexport function handleTask(x: number): number {\n  return computeScore(x);\n}\n",
    )
    .unwrap();

    fs::write(
        root.join("tests/service.test.ts"),
        "import { handleTask } from '../src/service';\ndescribe('handleTask', () => {\n  it('works', () => handleTask(2));\n});\n",
    )
    .unwrap();

    fs::write(
        root.join("apps/tokenpilot/src/drift.ts"),
        "import { bad } from '../../chrono/lib';\nexport function risky(x: string) { return eval(x); }\n",
    )
    .unwrap();

    dir
}

#[test]
fn explain_impact_rca_review_and_focused_tests_work_end_to_end() {
    let dir = create_intel_workspace();
    let root = dir.path();
    let cfg = CoreConfig::new(PathBuf::from(root), true).expect("cfg");
    let mut store = IndexStore::open(cfg.db_path()).expect("open");
    store.index_workspace(root).expect("index");

    // Record a verified fix memory for RCA lookup
    store
        .put_memory(
            root,
            "fix",
            "fix_compute_score",
            "computeScore overflow fixed by clamping input",
            &["src/core.ts".to_string()],
        )
        .expect("put_memory");

    // 1. Code explanation via RPC
    let exp = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":1,"method":"intel.explain","params":{"target":"computeScore"}}"#,
        &cfg,
    );
    let exp_val = exp.result.unwrap();
    assert_eq!(exp_val["rel_path"], "src/core.ts");
    assert!(exp_val["live_source"].as_str().unwrap().contains("return n + 1"));
    assert!(exp_val["callers"].as_array().unwrap().iter().any(|c| c == "src/service.ts"));
    assert_eq!(exp_val["linked_requirements"][0], "TP-07");

    // 2. Transitive change-impact blast radius (src/core.ts -> src/service.ts -> tests/service.test.ts)
    let impact = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":2,"method":"intel.impact","params":{"files":["src/core.ts"]}}"#,
        &cfg,
    );
    let imp_val = impact.result.unwrap();
    assert!(imp_val["impacted_files"].as_array().unwrap().iter().any(|f| f == "src/service.ts"));
    assert!(imp_val["affected_tests"].as_array().unwrap().iter().any(|t| t == "tests/service.test.ts"));
    assert_eq!(imp_val["affected_requirements"][0], "TP-07");
    assert!(!imp_val["doc_update_proposals"].as_array().unwrap().is_empty());

    // 3. Focused test selection
    let tests_res = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":3,"method":"intel.select_tests","params":{"files":["src/core.ts"]}}"#,
        &cfg,
    );
    let sel = tests_res.result.unwrap();
    assert_eq!(sel["selected_tests"][0], "tests/service.test.ts");

    // 4. RCA investigation matches both symbol and verified fix memory
    let rca = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":4,"method":"intel.rca","params":{"symptom":"computeScore overflow"}}"#,
        &cfg,
    );
    let rca_val = rca.result.unwrap();
    assert!(!rca_val["candidate_symbols"].as_array().unwrap().is_empty());
    assert_eq!(rca_val["matching_verified_fixes"][0]["key"], "fix_compute_score");

    // 5. Security & architecture-drift review catches eval() and cross-app import
    let rev = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":5,"method":"intel.review","params":{}}"#,
        &cfg,
    );
    let findings = rev.result.unwrap()["findings"].as_array().unwrap().clone();
    assert!(findings.iter().any(|f| f["category"] == "security" && f["rel_path"] == "apps/tokenpilot/src/drift.ts"));
    assert!(findings.iter().any(|f| f["category"] == "architecture_drift"));
}

#[test]
fn task_decomposition_templates_and_privacy_aware_routing() {
    let dir = TempDir::new().expect("tempdir");
    let cfg = CoreConfig::new(PathBuf::from(dir.path()), true).expect("cfg");

    let dec = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":1,"method":"intel.decompose","params":{"goal":"Implement feature using Rust. Never leak secrets. Verify >90% coverage."}}"#,
        &cfg,
    );
    let steps = dec.result.unwrap()["steps"].as_array().unwrap().clone();
    assert_eq!(steps.len(), 4);
    assert!(steps[1]["details"].as_str().unwrap().contains("Never leak secrets"));

    let tmpl = handle_rpc_line(r#"{"jsonrpc":"2.0","id":2,"method":"intel.templates"}"#, &cfg);
    assert!(tmpl.result.unwrap()["templates"].as_array().unwrap().len() >= 4);

    // Local-only active -> routes to local LLM + tp-core
    let route_local = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":3,"method":"intel.route","params":{"task_kind":"refactor","complexity":"L"}}"#,
        &cfg,
    );
    assert!(route_local.result.unwrap()["recommended_target"].as_str().unwrap().contains("local-llm"));

    // Explicit remote opt-in -> routes by complexity tier
    let _ = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":4,"method":"privacy.set","params":{"local_only":false,"daily_token_budget":50000,"allow_external_upload":true}}"#,
        &cfg,
    );
    let route_remote = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":5,"method":"intel.route","params":{"task_kind":"architecture","complexity":"XL"}}"#,
        &cfg,
    );
    assert!(route_remote.result.unwrap()["recommended_target"].as_str().unwrap().contains("high-reasoning-tier"));

    let route_xs = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":6,"method":"intel.route","params":{"task_kind":"typo","complexity":"XS"}}"#,
        &cfg,
    );
    assert!(route_xs.result.unwrap()["recommended_target"].as_str().unwrap().contains("fast-tier"));

    let route_m = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":7,"method":"intel.route","params":{"task_kind":"feature","complexity":"M"}}"#,
        &cfg,
    );
    assert!(route_m.result.unwrap()["recommended_target"].as_str().unwrap().contains("balanced-tier"));
}

#[test]
fn intel_edge_cases_manifest_tests_unsafe_and_oversized_symbols() {
    let dir = TempDir::new().expect("tempdir");
    let root = dir.path();
    fs::create_dir_all(root.join("src")).unwrap();

    let mut long_rust = String::from("pub fn huge_fn() {\n    unsafe { }\n");
    for i in 0..85 {
        long_rust.push_str(&format!("    let _x{i} = {i};\n"));
    }
    long_rust.push_str("}\n");
    fs::write(root.join("src/big.rs"), long_rust).unwrap();
    fs::write(root.join("Cargo.toml"), "[package]\nname=\"demo\"\n").unwrap();

    let cfg = CoreConfig::new(PathBuf::from(root), true).expect("cfg");
    let mut store = IndexStore::open(cfg.db_path()).expect("open");
    store.index_workspace(root).expect("index");

    // Missing symbol returns null
    let missing = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":1,"method":"intel.explain","params":{"target":"nonexistent_xyz"}}"#,
        &cfg,
    );
    assert!(missing.result.unwrap().is_null());

    // Explain by exact rel_path fallback
    let by_path = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":2,"method":"intel.explain","params":{"target":"src/big.rs"}}"#,
        &cfg,
    );
    assert_eq!(by_path.result.unwrap()["name"], "huge_fn");

    // Filtered review catches both unsafe block and >80-line symbol
    let rev = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":3,"method":"intel.review","params":{"files":["src/big.rs"]}}"#,
        &cfg,
    );
    let findings = rev.result.unwrap()["findings"].as_array().unwrap().clone();
    assert!(findings.iter().any(|f| f["category"] == "security"));
    assert!(findings.iter().any(|f| f["category"] == "refactoring"));

    // Manifest change triggers run_all_recommended = true
    let sel = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":4,"method":"intel.select_tests","params":{"files":["Cargo.toml"]}}"#,
        &cfg,
    );
    assert_eq!(sel.result.unwrap()["run_all_recommended"], true);

    // RCA with no matches returns fallback check recommendation
    let rca_none = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":5,"method":"intel.rca","params":{"symptom":"zzz_unrelated"}}"#,
        &cfg,
    );
    assert!(!rca_none.result.unwrap()["recommended_checks"].as_array().unwrap().is_empty());
}
