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

### 2026-12-04 — Stage 1 / Phase 1.5 / Subphase 1.5.1 (Stage 1 Complete)
- Implemented Persistent Project Memory CRUD + live SHA-256 freshness audit (`memory.rs`: `memory.put`, `memory.list`, `memory.get`, `memory.delete`) and exposed `tp_memory_put`/`tp_memory_list` in `tp-mcp`.
- Built GitNexus-inspired Svelte 5 Knowledge Graph Explorer, Memory Inspector, and Context Pack Preview (`App.svelte`, `graphLayout.ts`, `bridge.ts`) wired to `WebviewMessageRouter` (`webviewHost.ts`) and bundled inside `tokenpilot.vsix`.
- Verified 15/15 Rust tests (`91.32%` line coverage, `100%` on `memory.rs`), 7/7 Vitest tests, TypeScript lint, and `tokenpilot.vsix` (`37.4 KB`).

### 2026-12-04 — Stage 2 / Phase 2.1 / Subphase 2.1.1
- Implemented `tiktoken-rs` BPE tokenizer counting (`tokenizer.rs`) and structured prompt extraction, 3-mode compression (`conservative`/`balanced`/`aggressive`), mandatory retention verification with safe fallback, and SQLite `prompt_audit` persistence (`prompt.rs`).
- Wired `prompt.extract`, `prompt.optimize`, `prompt.audit.list`, `prompt.audit.approve` into JSON-RPC, `optimize`/`prompt-audit` into `tp-cli`, and `tp_optimize_prompt` into `tp-mcp`.
- Verified 19/19 Rust tests (`90.85%` line coverage via `cargo llvm-cov`), `clippy`, and retention benchmark suite.

### 2026-12-04 — Stage 2 / Phase 2.2 / Subphase 2.2.1 (Stage 2 Complete)
- Implemented SQLite `usage_events` & `privacy_settings` analytics/budget/privacy engine + secret redactor (`analytics.rs`: measured provider vs. estimated local separation, upload gate, `ghp_`/`sk-`/`AKIA`/PEM redaction).
- Added documented IDE selection & clipboard prompt capture (`tokenpilot.captureSelection`, `tokenpilot.captureClipboard`) and `copyToClipboard` routing in `tp-extension`.
- Built Svelte 5 `PromptWorkbench.svelte` (side-by-side editable diff, retention checklist, approval + audit history) and `AnalyticsPanel.svelte` (measured vs. estimated KPIs, budget cap, local-only toggle, redactor preview) bundled in `tokenpilot.vsix` (`42.23 KB`).
- Verified 21/21 Rust tests (`90.65%` line coverage via `cargo llvm-cov`), 7/7 Vitest tests, TypeScript lint, and `clippy`.

### 2026-12-04 — Stage 3 / Phase 3.1 / Subphase 3.1.1
- Implemented Development Intelligence Core (`crates/tp-core/src/intel.rs`): symbol explanation (`explain_symbol`), transitive blast-radius analysis (`analyze_change_impact`), root-cause bug investigation + verified issue memory matching with FTS5 fallback (`investigate_bug`), refactoring/security/architecture-drift reviewer (`review_and_drift_check`), focused test selector (`select_focused_tests`), task decomposition (`decompose_task`), reusable prompt templates (`list_prompt_templates`), and privacy-aware model/local-LLM router (`recommend_model_route`).
- Exposed `intel.explain`, `intel.impact`, `intel.rca`, `intel.review`, `intel.select_tests`, `intel.decompose`, `intel.templates`, and `intel.route` via JSON-RPC (`lib.rs`), webview host allowlist (`webviewHost.ts`), and `tp-cli` (`explain`, `impact`, `review`, `select-tests`).
- Verified 24/24 Rust tests (`91.41%` line coverage overall via `cargo llvm-cov`, `93.45%` on `intel.rs`), `0` clippy warnings, 7/7 Vitest tests, TypeScript lint, and `pnpm build`.

### 2026-12-04 — Stage 3 / Phase 3.2 / Subphase 3.2.1 (Stage 3 Complete — Release Ready)
- Exposed all 8 Development Intelligence tools in `packages/tp-mcp/src/server.ts` (`tp_explain`, `tp_impact`, `tp_rca`, `tp_review`, `tp_select_tests`, `tp_decompose`, `tp_templates`, `tp_route_model` — 16 tools total) with updated contract tests in `packages/tp-mcp/test/server.test.ts` and `packages/tp-extension/test/webviewHost.test.ts`.
- Built Svelte 5 `IntelligencePanel.svelte` and integrated the `intelligence` workbench tab + prompt-template handoff in `App.svelte`.
- Fixed build ordering in `package.json` (`tp-webview` before workspace copy) and `-o tokenpilot.vsix` packaging output (`17 files, 44.58 KB`), synced `README.md`, `docs/TECHNICAL_ARCHITECTURE.md`, and `docs/UI_SPEC.md`, and verified `7/7` Vitest tests, `tsc --noEmit`, `secret_scan.py`, and zero broken/escaping standalone markdown links.

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.1
- Upgraded `rusqlite` to `0.43` (`libsqlite3-sys v0.40.0`) resolving `RUSTSEC-2026-0459`; verified `cargo audit` clean (`0` vulnerabilities), `clippy` clean, and `24/24` Rust tests (**91.41%** line coverage).

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.3
- Added self-contained standalone `.github/workflows/ci.yml` (`cargo audit`, `cargo llvm-cov >= 90%`, `clippy`, `pnpm audit --prod`, `pnpm test`, `pnpm lint`, `.vsix` packaging).

### 2026-12-05 — Stage 12 / Phase 12.1 / Subphase 12.1.1
- Added `tokenpilot serve` HTTP + WebSocket JSON-RPC daemon (`crates/tp-cli/src/server.rs`) with automatic startup indexing, loopback security guard, and static asset serving.
- Upgraded `packages/tp-webview/src/lib/bridge.ts` & `App.svelte` to auto-connect over WebSocket/HTTP `/rpc` when opened in a browser and via `acquireVsCodeApi()` in IDE hosts, eliminating the dead standalone preview state.
- Verified `26/26` Rust tests (**91.15%** `cargo llvm-cov`), `cargo audit` clean (`135` deps), `7/7` Vitest tests, `tsc --noEmit`, `pnpm audit --prod`, `tokenpilot.vsix` (`45.72 KB`), and live daemon serving `393` nodes / `3,642` edges on `http://127.0.0.1:4173`.

### 2026-12-05 — Stage 12 / Phase 12.1 / Subphase 12.1.2
- Added `tokenpilot hooks install | status | uninstall` in `crates/tp-cli/src/hooks.rs` (`post-commit` & `post-checkout` delimited blocks preserving custom hooks + worktree support).
- Added debounced `FileSystemWatcher` auto-indexing coordinator (`packages/tp-extension/src/watchCoordinator.ts`, `extension.ts`, `App.svelte` live `indexUpdated` refresh, `tokenpilot.indexing.*` settings).
- Verified `28/28` Rust tests (**91.27%** `llvm-cov`), `0` clippy warnings, `9/9` Vitest tests (`5` files), `tsc --noEmit`, `pnpm audit --prod`, and `tokenpilot.vsix` (`20 files, 48.94 KB`).

### 2026-12-05 — Stage 12 / Phase 12.1 / Subphase 12.1.3 (Phase 12.1 Complete)
- Implemented local deterministic TF-IDF sparse vector index (`crates/tp-core/src/semantic.rs`, SQLite `semantic_vectors` & `semantic_idf` in `store.rs`), `semantic.search` RPC, and 4-signal retrieval fusion in `retrieval.rs` (Exact AST + FTS5 + TF-IDF Cosine + Graph Degree Centrality), surfacing savings % vs. raw repo in `ContextPack` and `App.svelte`.
- Added `local_semantic_retrieval_and_token_reduction_benchmark` proving `>=45%` token reduction vs. raw multi-file dumps with `100%` definition/caller/test recall.
- Verified `29/29` Rust tests (**91.55%** `llvm-cov`), `cargo audit` clean (`135` deps), `9/9` Vitest tests, `tsc --noEmit`, `pnpm audit --prod`, and `tokenpilot.vsix` (`49.06 KB`).

### 2026-12-05 — Stage 12 / Phase 12.2 / Subphase 12.2.1
- Added sandboxed `workspace.read_file` RPC in `tp-core/src/lib.rs` & `webviewHost.ts` for line-sliced code inspection.
- Replaced static SVG layout with 60 FPS Force-Directed HTML5 Canvas Graph (`forceGraph.ts`, `KnowledgeGraphCanvas.svelte` with cluster glows, curved Bezier edges, hover spotlight, pan/zoom/drag & live Minimap), nested Folder Explorer (`fileTree.ts`, fixed header clipping), and Slide-Over Syntax-Highlighted Code & Neighbor Inspector (`syntaxHighlight.ts`, `App.svelte`).
- Verified `29/29` Rust tests (**90.81%** `llvm-cov`), `10/10` Vitest tests, `tsc --noEmit`, `pnpm audit --prod`, `tokenpilot.vsix` (`55.88 KB`), and live daemon endpoints on `:4173`.

### 2026-12-05 — Stage 12 / Phase 12.2 / Subphase 12.2.2
- Upgraded `PromptWorkbench.svelte` (`lib/promptDiff.ts`) with multi-model estimated token/cost savings meters (`GPT-4o`, `Claude Sonnet`, `Gemini Pro`, `Ollama`), word-level LCS inline visual diff highlights, mandatory-requirement lock chips with custom pinning and missing-clause re-injection, and one-click **"Optimize + Minimal Repo Context Pack"** Markdown bundle export + `avoided_context_tokens` analytics tracking.
- Linked `IntelligencePanel.svelte` (`lib/graphOverlay.ts`) directly to `KnowledgeGraphCanvas.svelte` & `App.svelte` so **Explain**, **Blast-Radius Impact**, **RCA**, and **Architecture Drift Review** illuminate impacted/candidate/risky nodes (`#F43F5E` halos + spotlight dimming + dismissible overlay pill) and send contextual briefs to the Prompt Workbench.
- Verified `15/15` Vitest tests (`6` files), `tsc --noEmit`, `pnpm audit --prod` (`0` vulns), `tokenpilot.vsix` (`20 files, 61.61 KB`), and `29/29` Rust tests (**90.81%** `cargo llvm-cov`).

### 2026-12-05 — Stage 12 / Phase 12.2 / Subphase 12.2.3 (Phase 12.2 & Stage 12 Complete)
- Implemented opt-in local Ollama & remote provider HTTP bridge (`crates/tp-core/src/provider.rs`, `ureq 3.5.2`) exposing `provider.models` and `provider.execute` JSON-RPCs (`lib.rs`, `webviewHost.ts`): loopback Ollama (`127.0.0.1`/`localhost`) runs seamlessly under `local_only == true` with secret redaction, while remote URLs (`OpenAI`/`Anthropic`) remain strictly blocked unless explicitly opted in and within `daily_token_budget`; real API token counts record as `measured_provider` in SQLite `usage_events`.
- Upgraded `AnalyticsPanel.svelte` (`lib/analyticsCharts.ts`) with responsive SVG Original-vs-Sent-vs-Saved Grouped Bar Chart, Telemetry Distribution Donut, budget progress bar, and live Ollama/Provider Bridge UI.
- Polished `KnowledgeGraphCanvas.svelte` (`untrack` camera effect eliminating Svelte 5 depth loop), `App.svelte` viewport-height CSS grid locking (Explorer height `708px`, zero overflow), and `index.html` favicon; verified `32/32` Rust tests (**90.30%** `llvm-cov`, `cargo audit` clean across `164` deps), `17/17` Vitest tests (`7` files), `tsc --noEmit`, `pnpm audit --prod` (`0` vulns), `tokenpilot.vsix` (`20 files, 65.48 KB`), and Playwright headless E2E across Explorer + all 6 tabs (`E2E_ERRORS: []`).

### 2026-12-05 — TokenPilot VSIX UX, Stdio MCP Server & Auto-Discovery Upgrade
- Added native `tokenpilot mcp` stdio MCP server (`crates/tp-cli/src/mcp.rs`, 16 tools mapped to `tp-core`) and executable Node stdio runner (`packages/tp-mcp/src/index.ts`, `"bin": "tokenpilot-mcp"`).
- Upgraded extension host (`packages/tp-extension/src/extension.ts`, `rpcClient.ts`, `package.json`, `README.md`):
  - Made every sidebar tree row clickable with icons/tooltips (`Health Check`, `Index Workspace`, `Open Knowledge Workbench`, `Pack Minimal Context from Selection`, `Setup Antigravity / VS Code MCP`), plus `view/title` buttons, `viewsWelcome` quick-actions, and `editor/context` right-click menu entries.
  - Added binary auto-discovery (`tokenpilot.coreBinaryPath` -> bundled `bin/` -> workspace `crates/target` -> `PATH`) and automatic `CoreClientManager` HTTP fallback (`tokenpilot.daemonUrl`, default `http://127.0.0.1:4173/rpc`), plus automatic startup status refresh and Antigravity `mcp_config.json` registration helper.
  - Replaced the 1-line extension README with full capabilities and honest token-savings guidance.
- Verified `34/34` Rust tests (**91.91%** `cargo llvm-cov`), `cargo clippy -- -D warnings`, `cargo audit` (0/164), `19/19` Vitest tests (`pnpm lint`, `pnpm audit --prod`), live Rust & Node MCP stdio roundtrips, packaged `tokenpilot.vsix` (`73.45 KB`), and `secret_scan.py` clean.

### 2026-12-05 — TokenPilot UX, Graph Stability, Prompt Compression & Dark UI Polish (`v0.1.2`)
- Fixed `IndexStatusSummary` schema mismatch in `tp-extension` (`files_total`, `symbols_total`, `edges_total`) eliminating `undefined files • undefined symbols` in Sidebar & Status Bar.
- Eliminated Graph hover strobe flicker in `KnowledgeGraphCanvas.svelte` (on-demand redraws, steady hover halo without full-canvas dimming) and reduced clutter in `App.svelte` (module-only `showSymbols = false` default, Scope folder selector, collapsible overlay drawer <780px, `"Pack Context"` inside Node Inspector, numbered `1..6` workflow tabs, and 3-step `"How It Saves"` quick-start bar).
- Upgraded `tp-core/src/prompt.rs` (`GRAMMAR_NORMALIZATIONS`, doublet/filler stripping, run-on clause structuring into bullets) + regression benchmark on messy conversational prompts (`prompt_tests.rs`), plus optional `AI Rewrite (Ollama)` in `PromptWorkbench.svelte`.
- Fixed scoped vs global form CSS (`:global(input, select, textarea, button)`) giving `IntelligencePanel` and `PromptWorkbench` uniform dark styling, bumped `tp-extension` to `0.1.2` (`76.07 KB` `.vsix`), and verified Playwright Chrome E2E (`E2E_ERRORS: []`).
