//! Tests for Persistent Project Memory CRUD and live SHA-256 freshness audit.

use std::fs;
use std::path::PathBuf;
use tempfile::TempDir;
use tp_core::store::IndexStore;
use tp_core::{handle_rpc_line, CoreConfig};

#[test]
fn memory_crud_and_live_freshness_audit() {
    let dir = TempDir::new().expect("tempdir");
    let root = dir.path();
    fs::write(root.join("arch.md"), "# Architecture v1\n").unwrap();
    fs::write(root.join("contract.md"), "# Contract v1\n").unwrap();

    let cfg = CoreConfig::new(PathBuf::from(root), true).expect("cfg");

    // 1. Put two memories via RPC
    let put1 = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":1,"method":"memory.put","params":{"category":"architecture","key":"arch_v1","content":"Use Rust + SQLite","source_refs":["arch.md"]}}"#,
        &cfg,
    );
    assert!(put1.error.is_none());
    assert_eq!(put1.result.unwrap()["freshness"], "fresh");

    let put2 = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":2,"method":"memory.put","params":{"category":"contract","key":"contract_v1","content":"Zero placeholders","source_refs":["contract.md"]}}"#,
        &cfg,
    );
    assert!(put2.error.is_none());

    // 2. List filtered & unfiltered
    let list_arch = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":3,"method":"memory.list","params":{"category":"architecture"}}"#,
        &cfg,
    );
    assert_eq!(list_arch.result.unwrap()["entries"].as_array().unwrap().len(), 1);

    // 3. Edit arch.md on disk -> memory.list & memory.get report 'stale' immediately!
    fs::write(root.join("arch.md"), "# Architecture v2\n").unwrap();
    let get_stale = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":4,"method":"memory.get","params":{"key":"arch_v1"}}"#,
        &cfg,
    );
    let stale_entry = get_stale.result.unwrap();
    assert_eq!(stale_entry["freshness"], "stale");
    assert_eq!(stale_entry["stale_refs"][0], "arch.md");

    // Filtering out stale leaves only contract_v1
    let only_fresh = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":5,"method":"memory.list","params":{"include_stale":false}}"#,
        &cfg,
    );
    let fresh_entries = only_fresh.result.unwrap()["entries"].as_array().unwrap().clone();
    assert_eq!(fresh_entries.len(), 1);
    assert_eq!(fresh_entries[0]["key"], "contract_v1");

    // 4. Delete source file -> freshness becomes 'missing'
    fs::remove_file(root.join("arch.md")).unwrap();
    let store = IndexStore::open(cfg.db_path()).expect("open");
    let missing_entry = store.get_memory(root, "arch_v1").expect("get").expect("some");
    assert_eq!(missing_entry.freshness, "missing");

    // 5. Delete memory entry
    let del = handle_rpc_line(
        r#"{"jsonrpc":"2.0","id":6,"method":"memory.delete","params":{"key":"arch_v1"}}"#,
        &cfg,
    );
    assert_eq!(del.result.unwrap()["deleted"], true);
    assert!(store.get_memory(root, "arch_v1").unwrap().is_none());
}
