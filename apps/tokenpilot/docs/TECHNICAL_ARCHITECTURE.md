# TokenPilot — Technical Architecture

## 1. Component Topology

```text
+-------------------------------------------------------------------+
|  Antigravity / VS Code Host (packages/tp-extension - TypeScript)  |
|   - Documented APIs: commands, TreeDataProvider, StatusBar,       |
|     WebviewPanel, FileSystemWatcher, LanguageModel/Clipboard APIs |
+------------------------+-----------------------+------------------+
                         | JSON-RPC over stdio   | PostMessage
                         v                       v
+------------------------+-------+   +-----------+------------------+
| `tp-cli / tp-server (Rust)`      |   | `tp-webview (Svelte 5 + TS)` |
|  - tp-core library             |   |  - Knowledge Graph Canvas    |
|  - HTTP/WS daemon (`serve`)    |   |  - Dual-Transport Bridge     |
|  - Tree-sitter AST extractors  |   |  - Prompt Diff Workbench     |
|  - SQLite + FTS5 + Vector idx  |   |  - Memory & Traceability     |
|  - Tiktoken tokenizer engine   |   |  - Token Analytics Dashboard |
+------------------------+-------+   +------------------------------+
                         ^
                         | MCP stdio / HTTP+WS JSON-RPC
+------------------------+------------------------------------------+
| packages/tp-mcp (MCP Server exposing tools/resources to agents)   |
+-------------------------------------------------------------------+
```

## 2. Workspace Layout (`apps/tokenpilot/`)
- `crates/tp-core/` — Pure Rust library: file walker (`.gitignore` + generated-file rules), Tree-sitter AST parser, symbol/edge graph builder, SQLite/FTS5 repository & memory DB, Git SHA/diff staleness engine, `tiktoken-rs` tokenizer & prompt optimizer, context packer, analytics/privacy/redactor store, and development intelligence engine (`intel.rs`).
- `crates/tp-cli/` — Native CLI binary (`tokenpilot`) exposing `health`, `index`, `status`, `search`, `graph`, `trace`, `context`, `optimize`, `prompt-audit`, `analytics`, `redact`, `explain`, `impact`, `review`, `select-tests`, `hooks` (`install`/`status`/`uninstall` for `.git/hooks/post-commit` & `post-checkout`), `serve` (localhost HTTP/WebSocket JSON-RPC daemon + Webview static host), `--version`, and `--stdio-rpc` mode for the IDE extension & MCP server.
- `packages/tp-extension/` — VS Code / Antigravity extension managing lifecycle, spawning `tp-cli --stdio-rpc`, debounced `FileSystemWatcher` incremental re-indexing (`watchCoordinator.ts`), registering commands/views (`openDashboard`, `healthCheck`, `captureSelection`, `captureClipboard`), and hosting Webviews.
- `packages/tp-webview/` — Svelte 5 SPA compiled into extension webview assets and served standalone via `tokenpilot serve` (`Graph`, `Prompt`, `Intelligence`, `Memory`, `Context`, `Analytics`), backed by dual-transport `WebviewBridge` (`vscode` postMessage or live `ws://`/`http://` JSON-RPC).
- `packages/tp-mcp/` — Model Context Protocol server exposing 16 local tools (`tp_health`, `tp_search`, `tp_graph`, `tp_trace`, `tp_context_pack`, `tp_memory_put`, `tp_memory_list`, `tp_optimize_prompt`, `tp_explain`, `tp_impact`, `tp_rca`, `tp_review`, `tp_select_tests`, `tp_decompose`, `tp_templates`, `tp_route_model`).

## 3. SQLite + FTS5 Data Model (`.tokenpilot/index.db`)
- `files(id, rel_path, language, sha256, mtime_ns, size_bytes, indexed_commit, stale)`
- `symbols(id, file_id, name, kind, signature, start_line, end_line, doc_summary)`
- `edges(src_symbol_id, dst_symbol_id, edge_kind, target_path, weight)` (`imports`, `calls`, `tests`, `implements_req`)
- `symbols_fts` (`VIRTUAL TABLE USING fts5` on symbol name, signature, `rel_path`, doc)
- `semantic_vectors(id, file_id, rel_path, symbol_name, start_line, end_line, tf_json)` & `semantic_idf(term, idf)` (deterministic identifier + char-3gram TF-IDF sparse vectors for semantic retrieval)
- `memory_entries(id, category, key, content, source_refs_json, source_hashes_json, freshness, updated_at)`
- `prompt_audit(id, mode, model, orig_tokens, opt_tokens, retention_ok, warnings_json, approved, created_at)`
- `usage_events(id, task_id, model, measurement_type, input_tokens, output_tokens, avoided_tokens, created_at)`

## 4. Freshness & Anti-Stale Invariant
Before serving any `file_summary` or `memory_entry`, `tp-core` computes the live file SHA-256 on disk (or `git status` dirty set). If any referenced file hash differs from `source_hashes_json`, the entry is flagged `stale` (`freshness != 'fresh'`), excluded from authoritative context packs, and triggers targeted incremental re-indexing of only the modified files.
