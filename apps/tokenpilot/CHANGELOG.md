# TokenPilot Changelog

Append-only history for `apps/tokenpilot`.

## [Unreleased]

### 2026-12-04 — Stage 1 / Phase 1.1 / Subphase 1.1.1
- Authored standalone `README.md`, `CHANGELOG.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/TECHNICAL_ARCHITECTURE.md`, `docs/SECURITY.md`, and `docs/UI_SPEC.md`.

### 2026-12-04 — Stage 1 / Phase 1.2 / Subphase 1.2.1
- Implemented Rust workspace (`crates/Cargo.toml`, `tp-core`, `tp-cli`) with JSON-RPC 2.0 stdio server (`health.ping`, `workspace.info`).
- Implemented `pnpm` workspace (`packages/tp-extension`, `packages/tp-webview` Svelte 5 shell, `packages/tp-mcp` stdio server) and verified `.vsix` packaging (`tokenpilot.vsix`).

### 2026-12-04 — Stage 1 / Phase 1.3 / Subphase 1.3.1
- Implemented `.gitignore`-aware repository walker (`walker.rs`), Tree-sitter AST symbol/import/call/test/requirement-ref extractor (`parser.rs`), and SQLite + FTS5 persistent incremental store (`store.rs`) in `tp-core`.
- Wired `index`, `status`, `search` CLI subcommands and `index.run`, `index.status`, `symbols.search` JSON-RPC methods in `tp-cli`.
- Verified 11/11 Rust tests (`91.15%` line coverage via `cargo llvm-cov`), `clippy`, and live `StdioRpcClient` tests.

### 2026-12-04 — Stage 1 / Phase 1.4 / Subphase 1.4.1
- Implemented Knowledge Graph traversal & requirement-to-code-to-test traceability (`graph.rs`) and task-aware hybrid context pack + anti-stale live-disk fallback (`retrieval.rs`).
- Wired `graph`, `trace`, `context` into `tp-cli`, JSON-RPC endpoints, and `tp-mcp` tools (`tp_search`, `tp_graph`, `tp_trace`, `tp_context_pack`).
- Verified 14/14 Rust tests (`91.01%` line coverage via `cargo llvm-cov`), `clippy`, and 3/3 Vitest tests.
