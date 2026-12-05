//! Tests for Knowledge Graph traversal, requirement traceability, and anti-stale context retrieval.

use std::fs;
use std::path::PathBuf;
use tempfile::TempDir;
use tp_core::retrieval::ContextRequest;
use tp_core::store::IndexStore;
use tp_core::{handle_rpc_line, CoreConfig};

fn make_linked_project() -> TempDir {
    let dir = TempDir::new().expect("tempdir");
    let root = dir.path();
    fs::create_dir_all(root.join("src")).unwrap();
    fs::create_dir_all(root.join("tests")).unwrap();
    fs::create_dir_all(root.join("docs")).unwrap();

    fs::write(
        root.join("docs/SPEC.md"),
        "# Auth Spec\nCovers TP-06 and TP-04.\n",
    )
    .unwrap();

    fs::write(
        root.join("src/helper.ts"),
        "export function scoreMatch(x: number): number { return x * 2; }\n",
    )
    .unwrap();

    fs::write(
        root.join("src/retriever.ts"),
        "import { scoreMatch } from './helper';\n// Implements TP-06\nexport function retrieveContext(q: string): number {\n  return scoreMatch(q.length);\n}\n",
    )
    .unwrap();

    fs::write(
        root.join("tests/retriever.test.ts"),
        "import { retrieveContext } from '../src/retriever';\n// Verifies TP-06\ndescribe('retrieveContext', () => {\n  it('scores', () => retrieveContext('abc'));\n});\n",
    )
    .unwrap();

    dir
}

#[test]
fn knowledge_graph_imports_neighbors_and_requirement_traceability() {
    let dir = make_linked_project();
    let root = dir.path();
    let mut store = IndexStore::open(IndexStore::default_db_path(root)).expect("open");
    store.index_workspace(root).expect("index");

    let graph = store.build_knowledge_graph(None, true).expect("graph");
    assert!(graph.stats.file_count >= 4);
    assert!(graph.stats.symbol_count >= 2);
    assert!(graph.stats.requirement_count >= 2);
    assert!(graph.edges.iter().any(|e| {
        e.source == "file:src/retriever.ts"
            && e.target == "file:src/helper.ts"
            && e.kind == "imports"
    }));

    let filtered = store.build_knowledge_graph(Some("src/"), false).expect("filtered");
    assert!(filtered.nodes.iter().all(|n| {
        n.rel_path.as_deref().is_none_or(|p| p.starts_with("src/"))
            || n.kind == "file"
    }));
    assert!(!filtered.edges.iter().any(|e| e.kind == "calls"));

    let sub = store.subgraph_neighbors("src/retriever.ts", 1).expect("neighbors");
    assert!(sub.nodes.iter().any(|n| n.id == "file:src/retriever.ts"));
    assert!(sub.nodes.iter().any(|n| n.id == "file:src/helper.ts"));

    let trace = store.trace_requirement("tp-06").expect("trace");
    assert_eq!(trace.requirement_id, "TP-06");
    assert_eq!(trace.docs, vec!["docs/SPEC.md"]);
    assert_eq!(trace.implementations, vec!["src/retriever.ts"]);
    assert_eq!(trace.tests, vec!["tests/retriever.test.ts"]);
    assert!(trace.related_symbols.iter().any(|s| s.contains("retrieveContext")));
}

#[test]
fn context_pack_deduplicates_respects_budget_and_reloads_stale_live_source() {
    let dir = make_linked_project();
    let root = dir.path();
    let mut store = IndexStore::open(IndexStore::default_db_path(root)).expect("open");
    store.index_workspace(root).expect("index");

    let pack1 = store
        .build_context_pack(
            root,
            &ContextRequest {
                query: "retrieveContext".to_string(),
                token_budget: 2000,
                max_items: 10,
                include_neighbors: true,
            },
        )
        .expect("pack1");
    assert!(!pack1.chunks.is_empty());
    assert_eq!(pack1.chunks[0].rel_path, "src/retriever.ts");
    assert_eq!(pack1.chunks[0].source_kind, "exact_symbol");
    assert_eq!(pack1.chunks[0].freshness, "fresh");
    assert!(pack1.deduplicated_count >= 1); // FTS5 duplicate of same range deduplicated
    assert!(pack1.stale_files_reloaded.is_empty());

    // Modify src/retriever.ts on disk WITHOUT re-indexing -> must NEVER serve stale summary/offsets
    fs::write(
        root.join("src/retriever.ts"),
        "export function retrieveContext(q: string): number { return 999; }\n",
    )
    .unwrap();

    let pack2 = store
        .build_context_pack(
            root,
            &ContextRequest {
                query: "retrieveContext".to_string(),
                token_budget: 2000,
                max_items: 10,
                include_neighbors: false,
            },
        )
        .expect("pack2");
    assert_eq!(pack2.stale_files_reloaded, vec!["src/retriever.ts"]);
    assert_eq!(pack2.chunks[0].freshness, "stale_reloaded_live");
    assert!(pack2.chunks[0].snippet.contains("return 999"));

    let empty = store
        .build_context_pack(
            root,
            &ContextRequest {
                query: "   ".to_string(),
                token_budget: 500,
                max_items: 5,
                include_neighbors: false,
            },
        )
        .expect("empty");
    assert!(empty.chunks.is_empty());
}

#[test]
fn rpc_exposes_graph_neighbors_trace_and_context_pack() {
    let dir = make_linked_project();
    let cfg = CoreConfig::new(PathBuf::from(dir.path()), true).expect("cfg");
    assert!(handle_rpc_line(r#"{"jsonrpc":"2.0","id":1,"method":"index.run"}"#, &cfg).error.is_none());

    let g = handle_rpc_line(r#"{"jsonrpc":"2.0","id":2,"method":"graph.export","params":{}}"#, &cfg);
    assert!(g.result.unwrap()["stats"]["node_count"].as_u64().unwrap() >= 4);

    let n = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":3,"method":"graph.neighbors","params":{"target":"src/retriever.ts","depth":1}}"#,
        &cfg,
    );
    assert!(n.error.is_none());

    let t = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":4,"method":"graph.trace","params":{"requirement_id":"TP-06"}}"#,
        &cfg,
    );
    assert_eq!(t.result.unwrap()["implementations"][0], "src/retriever.ts");

    let c = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":5,"method":"context.pack","params":{"query":"retrieveContext","token_budget":1000}}"#,
        &cfg,
    );
    assert_eq!(c.result.unwrap()["chunks"][0]["rel_path"], "src/retriever.ts");

    let sem = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":6,"method":"semantic.search","params":{"query":"scoring helper match","limit":5}}"#,
        &cfg,
    );
    assert!(sem.error.is_none());
    assert!(!sem.result.unwrap()["matches"].as_array().unwrap().is_empty());
}

#[test]
fn local_semantic_retrieval_and_token_reduction_benchmark() {
    use tp_core::semantic::{extract_semantic_features, tfidf_cosine_similarity};

    let dir = TempDir::new().expect("tempdir");
    let root = dir.path();
    fs::create_dir_all(root.join("src")).unwrap();
    fs::create_dir_all(root.join("tests")).unwrap();

    // Target auth/session files + test (should be retained 100%)
    fs::write(
        root.join("src/bearer_session.ts"),
        "export interface SessionClaims { userId: string; expiresAt: number; }\nexport function validateCredentialTimeout(token: string, nowSec: number): boolean {\n  return token.length > 10 && nowSec < 9999999999;\n}\n",
    )
    .unwrap();
    fs::write(
        root.join("src/auth_gateway.ts"),
        "import { validateCredentialTimeout } from './bearer_session';\nexport function authenticateRequest(header: string, clock: number): boolean {\n  return validateCredentialTimeout(header.trim(), clock);\n}\n",
    )
    .unwrap();
    fs::write(
        root.join("tests/auth_gateway.test.ts"),
        "import { authenticateRequest } from '../src/auth_gateway';\ndescribe('authenticateRequest', () => {\n  it('validates session expiry', () => authenticateRequest('tok_1234567890', 100));\n});\n",
    )
    .unwrap();

    // Realistic multi-file noise / unrelated domain files inflating raw dump
    for (idx, domain) in [
        "billing_ledger",
        "invoice_pdf",
        "shipping_tracker",
        "warehouse_bins",
        "telemetry_exporter",
        "email_templates",
        "tax_calculator",
        "csv_importer",
    ]
    .iter()
    .enumerate()
    {
        let mut body = format!("// Domain module {domain}\n");
        for fn_i in 0..10 {
            body.push_str(&format!(
                "export function {domain}_handler_{fn_i}(input: number): number {{ return input + {idx} + {fn_i}; }}\n"
            ));
        }
        fs::write(root.join(format!("src/{domain}.ts")), body).unwrap();
    }

    let cfg = CoreConfig::new(root.to_path_buf(), true).unwrap();
    let mut store = IndexStore::open(cfg.db_path()).unwrap();
    store.index_workspace(root).unwrap();

    // 1. Conceptual query (partial stem/semantic match: "validateCredentialTimeout" / "authenticate")
    let sem_hits = store.search_semantic("credential validation expiry timeout session", 5).unwrap();
    assert!(!sem_hits.is_empty());
    assert_eq!(sem_hits[0].rel_path, "src/bearer_session.ts");
    assert!(store.search_semantic("   ", 5).unwrap().is_empty());
    assert!(tfidf_cosine_similarity(&extract_semantic_features(""), &extract_semantic_features("a"), &Default::default()) == 0.0);

    // 2. Refactoring / code-review benchmark query: must cut >= 45% tokens vs raw repo dump while retaining definition + caller + test
    let pack = store
        .build_context_pack(
            root,
            &ContextRequest {
                query: "validateCredentialTimeout authenticateRequest".into(),
                token_budget: 900,
                max_items: 8,
                include_neighbors: true,
            },
        )
        .unwrap();

    assert!(pack.raw_workspace_tokens_estimate > 500);
    assert!(
        pack.reduction_vs_raw_pct >= 45.0,
        "Expected >= 45% token reduction vs raw multi-file dump, got {}% (packed={}, raw={})",
        pack.reduction_vs_raw_pct,
        pack.total_estimated_tokens,
        pack.raw_workspace_tokens_estimate
    );

    let retained_paths: Vec<&str> = pack.chunks.iter().map(|c| c.rel_path.as_str()).collect();
    assert!(retained_paths.contains(&"src/bearer_session.ts"));
    assert!(retained_paths.contains(&"src/auth_gateway.ts"));
    assert!(retained_paths.contains(&"tests/auth_gateway.test.ts"));
}
