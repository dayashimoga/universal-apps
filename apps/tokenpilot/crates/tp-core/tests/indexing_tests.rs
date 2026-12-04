//! Integration tests for Tree-sitter AST parsing, .gitignore walking, SQLite FTS5, and incremental invalidation.

use std::fs;
use std::path::PathBuf;
use tempfile::TempDir;
use tp_core::parser::parse_source;
use tp_core::store::IndexStore;
use tp_core::walker::{walk_workspace, Language};
use tp_core::{handle_rpc_line, CoreConfig};

fn create_sample_repo() -> TempDir {
    let dir = TempDir::new().expect("tempdir");
    let root = dir.path();

    fs::write(root.join(".gitignore"), "ignored_dir/\n*.log\n").unwrap();
    fs::create_dir_all(root.join("ignored_dir")).unwrap();
    fs::write(root.join("ignored_dir/skip.rs"), "fn never_indexed() {}").unwrap();
    fs::write(root.join("debug.log"), "fn also_skipped() {}").unwrap();

    fs::create_dir_all(root.join("src")).unwrap();
    fs::write(
        root.join("src/engine.rs"),
        r#"
use std::collections::HashMap;

pub struct TokenEngine {
    pub count: usize,
}

impl TokenEngine {
    pub fn compress_prompt(&self) -> usize {
        helper_fn(self.count)
    }
}

fn helper_fn(n: usize) -> usize { n }

#[test]
fn test_compress_works() {
    let _ = helper_fn(1);
}
"#,
    )
    .unwrap();

    fs::write(
        root.join("src/client.ts"),
        r#"
import { RpcClient } from "./rpc";
export interface PromptResult { saved: number; }
export class PromptWorkbench {
  optimizePrompt(): number { return 42; }
}
export function runDiagnostics(): void {}
"#,
    )
    .unwrap();

    fs::write(
        root.join("src/analyzer.py"),
        r#"
from pathlib import Path

class GraphAnalyzer:
    pass

def analyze_deps():
    return []

def test_analyzer():
    analyze_deps()
"#,
    )
    .unwrap();

    fs::write(
        root.join("src/App.svelte"),
        r#"<script lang="ts">
export function renderGraphNode() { return 1; }
</script>
<div>Graph</div>
"#,
    )
    .unwrap();

    fs::write(
        root.join("src/game.gd"),
        "extends Node2D\nclass_name RoadCar\nsignal crashed\nfunc _physics_process(delta):\n\tpass\n",
    )
    .unwrap();

    fs::write(
        root.join("src/calendar.dart"),
        "import 'package:flutter/material.dart';\nclass ChronoMonthView {}\n",
    )
    .unwrap();

    fs::write(
        root.join("README.md"),
        "# TokenPilot Core\nImplements TP-04 and TP-05.\n",
    )
    .unwrap();

    dir
}

#[test]
fn walker_respects_gitignore_and_detects_languages() {
    let dir = create_sample_repo();
    let files = walk_workspace(dir.path()).expect("walk");
    let paths: Vec<&str> = files.iter().map(|f| f.rel_path.as_str()).collect();
    assert!(!paths.iter().any(|p| p.contains("ignored_dir") || p.ends_with(".log")));
    assert!(paths.contains(&"src/engine.rs"));
    assert!(paths.contains(&"src/client.ts"));
    assert!(paths.contains(&"src/analyzer.py"));
    assert!(paths.contains(&"src/App.svelte"));
    assert!(paths.contains(&"src/game.gd"));
    assert!(paths.contains(&"src/calendar.dart"));
    assert!(paths.contains(&"README.md"));
}

#[test]
fn parser_extracts_symbols_edges_and_requirement_refs() {
    let md = parse_source(&Language::Markdown, "# Title\nCovers TP-04 and CH-06.");
    assert_eq!(md.symbols[0].name, "Title");
    let reqs: Vec<&str> = md
        .edges
        .iter()
        .filter(|e| e.edge_kind == "implements_req")
        .map(|e| e.target.as_str())
        .collect();
    assert_eq!(reqs, vec!["TP-04", "CH-06"]);

    let rs = parse_source(
        &Language::Rust,
        "pub enum Mode { Fast }\npub trait Opt { fn run(&self); }\nmod sub {}\n",
    );
    assert!(rs.symbols.iter().any(|s| s.kind == "enum" && s.name == "Mode"));
    assert!(rs.symbols.iter().any(|s| s.kind == "trait" && s.name == "Opt"));
    assert!(rs.symbols.iter().any(|s| s.kind == "module" && s.name == "sub"));

    let ts_tests = parse_source(
        &Language::Tsx,
        "type Alias = string;\ndescribe('suite', () => { it('works', () => helper()); });\n",
    );
    assert!(ts_tests.symbols.iter().any(|s| s.kind == "type" && s.name == "Alias"));
    assert!(ts_tests.edges.iter().any(|e| e.edge_kind == "tests"));

    let js = parse_source(&Language::JavaScript, "import x from 'y';\nfunction jsFn() { return x(); }\n");
    assert!(js.symbols.iter().any(|s| s.name == "jsFn"));
    assert!(js.edges.iter().any(|e| e.edge_kind == "imports" && e.target == "y"));

    let py = parse_source(&Language::Python, "import os\ndef helper():\n    pass\n");
    assert!(py.edges.iter().any(|e| e.edge_kind == "imports"));

    let svelte_js = parse_source(&Language::Svelte, "<script>function plainJs() {}</script><p/>");
    assert!(svelte_js.symbols.iter().any(|s| s.name == "plainJs"));
    assert!(parse_source(&Language::Svelte, "<div/>").symbols.is_empty());

    let gd = parse_source(&Language::GdScript, "# comment\nfunc test_lane():\n\tpass\n");
    assert!(gd.symbols.iter().any(|s| s.kind == "test" && s.name == "test_lane"));

    let dart = parse_source(&Language::Dart, "// comment\nenum ThemeMode { neon }\n");
    assert!(dart.symbols.iter().any(|s| s.name == "ThemeMode"));

    assert!(parse_source(&Language::Json, "{\"a\":1}").symbols.is_empty());
    assert!(parse_source(&Language::Toml, "k = 1").symbols.is_empty());
}

#[test]
fn walker_skips_binary_and_oversized_files_and_flags_tests() {
    let dir = TempDir::new().expect("tempdir");
    fs::create_dir_all(dir.path().join("tests")).unwrap();
    fs::write(dir.path().join("tests/unit_test.rs"), "fn t() {}").unwrap();
    fs::write(dir.path().join("config.json"), "{}").unwrap();
    fs::write(dir.path().join("Cargo.toml"), "[package]").unwrap();
    fs::write(dir.path().join("binary.rs"), b"fn x()\0binary").unwrap();
    fs::write(dir.path().join("huge.rs"), vec![b'a'; 1_050_000]).unwrap();

    let files = walk_workspace(dir.path()).expect("walk");
    let names: Vec<&str> = files.iter().map(|f| f.rel_path.as_str()).collect();
    assert!(names.contains(&"tests/unit_test.rs"));
    assert!(names.contains(&"config.json"));
    assert!(names.contains(&"Cargo.toml"));
    assert!(!names.contains(&"binary.rs"));
    assert!(!names.contains(&"huge.rs"));
    assert!(files.iter().find(|f| f.rel_path == "tests/unit_test.rs").unwrap().is_test_file);
}

#[test]
fn incremental_indexing_fts5_search_and_memory_invalidation() {
    let dir = create_sample_repo();
    let root = dir.path();
    let mut store = IndexStore::open(IndexStore::default_db_path(root)).expect("open db");

    // 1. Initial full index
    let stats1 = store.index_workspace(root).expect("index1");
    assert_eq!(stats1.files_scanned, 7);
    assert_eq!(stats1.files_indexed, 7);
    assert_eq!(stats1.files_skipped_unchanged, 0);
    assert!(stats1.symbols_total >= 10);
    assert!(stats1.edges_total >= 5);

    // 2. FTS5 search finds Rust, TS, Python, Svelte, GDScript, Dart symbols
    let rust_hits = store.search_fts("compress_prompt", 10).expect("fts rust");
    assert_eq!(rust_hits[0].rel_path, "src/engine.rs");
    let ts_hits = store.search_fts("PromptWorkbench", 10).expect("fts ts");
    assert_eq!(ts_hits[0].rel_path, "src/client.ts");
    let py_hits = store.search_fts("GraphAnalyzer", 10).expect("fts py");
    assert_eq!(py_hits[0].rel_path, "src/analyzer.py");
    let svelte_hits = store.search_fts("renderGraphNode", 10).expect("fts svelte");
    assert_eq!(svelte_hits[0].rel_path, "src/App.svelte");
    let gd_hits = store.search_fts("RoadCar", 10).expect("fts gd");
    assert_eq!(gd_hits[0].rel_path, "src/game.gd");
    let dart_hits = store.search_fts("ChronoMonthView", 10).expect("fts dart");
    assert_eq!(dart_hits[0].rel_path, "src/calendar.dart");

    // 3. Second index with no changes skips all 7 files
    let stats2 = store.index_workspace(root).expect("index2");
    assert_eq!(stats2.files_indexed, 0);
    assert_eq!(stats2.files_skipped_unchanged, 7);

    // 4. Record fresh memory bound to src/engine.rs, then modify src/engine.rs -> stale detection + invalidation
    store
        .put_memory(
            root,
            "summary",
            "engine_summary",
            "TokenEngine compresses prompts",
            &["src/engine.rs".to_string()],
        )
        .expect("put_memory");

    fs::write(
        root.join("src/engine.rs"),
        "pub struct TokenEngineRenamed { pub v: u8 }\n",
    )
    .unwrap();

    let status_before = store.index_status(root).expect("status before");
    assert_eq!(status_before.stale_files, vec!["src/engine.rs"]);

    let stats3 = store.index_workspace(root).expect("index3");
    assert_eq!(stats3.files_indexed, 1);
    assert_eq!(stats3.files_skipped_unchanged, 6);
    assert_eq!(stats3.stale_memories_marked, 1);

    let status_after = store.index_status(root).expect("status after");
    assert!(status_after.stale_files.is_empty());
    assert_eq!(status_after.stale_memories, 1);

    // Old symbol removed from FTS5, new symbol indexed
    assert!(store.search_fts("compress_prompt", 10).unwrap().is_empty());
    assert!(store.search_fts("!!!", 10).unwrap().is_empty());
    assert_eq!(
        store.search_fts("TokenEngineRenamed", 10).unwrap()[0].rel_path,
        "src/engine.rs"
    );

    // 5. Remove file -> status detects missing file as stale, re-index cleans it
    fs::remove_file(root.join("src/calendar.dart")).unwrap();
    let status_deleted = store.index_status(root).expect("status deleted");
    assert!(status_deleted.stale_files.contains(&"src/calendar.dart".to_string()));
    let stats4 = store.index_workspace(root).expect("index4");
    assert_eq!(stats4.files_removed, 1);
    assert!(store.search_fts("ChronoMonthView", 10).unwrap().is_empty());
}

#[test]
fn rpc_endpoints_index_status_and_search_work_end_to_end() {
    let dir = create_sample_repo();
    let cfg = CoreConfig::new(PathBuf::from(dir.path()), true).expect("cfg");

    let run_res = handle_rpc_line(r#"{"jsonrpc":"2.0","id":1,"method":"index.run"}"#, &cfg);
    assert!(run_res.error.is_none());
    assert_eq!(run_res.result.unwrap()["files_indexed"], 7);

    let status_res = handle_rpc_line(r#"{"jsonrpc":"2.0","id":2,"method":"index.status"}"#, &cfg);
    assert!(status_res.error.is_none());
    assert_eq!(status_res.result.unwrap()["files_total"], 7);

    let search_res = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":3,"method":"symbols.search","params":{"query":"PromptWorkbench","limit":5}}"#,
        &cfg,
    );
    assert!(search_res.error.is_none());
    let matches = search_res.result.unwrap()["matches"].as_array().unwrap().clone();
    assert_eq!(matches[0]["rel_path"], "src/client.ts");
}
