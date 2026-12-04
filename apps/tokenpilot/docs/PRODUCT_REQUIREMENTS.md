# TokenPilot — Product Requirements Specification

## 1. Scope & Non-Goals
TokenPilot operates strictly through documented Antigravity / VS Code extension APIs, standard MCP (stdio), supported provider APIs, and clipboard/CLI fallbacks. It never assumes undocumented IDE prompt interception hooks or requires paid cloud services for core indexing, graph analysis, memory, or prompt optimization.

## 2. Detailed Requirements

| ID | Capability | Acceptance Criteria |
|---|---|---|
| `TP-01` | Core Platform & Packaging | Rust workspace (`tp-core`, `tp-cli`), TypeScript extension (`tp-extension`), Svelte Webview (`tp-webview`), and MCP server (`tp-mcp`) package cleanly into `.vsix` + Linux/Windows/macOS CLI binaries. |
| `TP-02` | Prompt Capture & Extraction | Captures prompts via workbench input, editor selection, clipboard watch (opt-in), CLI, or MCP; parses structured `objectives`, `requirements`, `constraints`, `exclusions`, `decisions`, `examples`, and `acceptance_criteria`. |
| `TP-03` | Semantic Compression & Retention | Three modes (`conservative`, `balanced`, `aggressive`) with deterministic fallback; real tokenizer counts (`cl100k_base` / `o200k_base` / model-calibrated); side-by-side diff editor; retention verification flagging any dropped mandatory constraint/exclusion; explicit user approval & audit history. |
| `TP-04` | Project Knowledge Graph | Tree-sitter AST extraction (TS/JS, Rust, Python, Dart, GDScript, config/docs) + import/call/test edges stored in SQLite/FTS5; interactive graph UI with search, node/edge filters, zoom/pan, and requirement-to-code-to-test traceability; Git-aware incremental re-index & stale-summary invalidation. |
| `TP-05` | Persistent Project Memory | Stores architecture decisions, contracts, file summaries, stage/phase/subphase status, bugs, verified fixes, test evidence, and limitations; every record carries `source_commit`, `content_hash`, and `freshness_state` (`fresh`, `stale`, `missing`). |
| `TP-06` | Intelligent Context Optimization | Task-aware retrieval fusing exact-symbol, FTS5 BM25, dependency graph hops, and optional local embeddings; deduplicates overlapping chunks; excludes generated/ignored paths; refuses to serve stale summaries in place of modified live source. |
| `TP-07` | Development Intelligence | Code explanation & navigation, blast-radius change-impact analysis, root-cause bug investigation + verified issue memory, refactoring/security/code review, architecture-drift detection, focused test selection, regression analysis, doc-update proposals, task decomposition, prompt templates, and model/local-LLM/MCP/CLI routing. |
| `TP-08` | Analytics, Budgets & Privacy | Tracks original vs. optimized tokens, context pack sizes, repeated context avoided, actual provider-reported usage (when API supplies it) vs. explicitly labeled estimated savings, per-task/project/model trends, configurable token/cost caps, and strict local-only mode. |
| `TP-09` | Honest Integrations | Zero silent source uploads; zero undocumented IDE internals; all visible controls wired to live Rust/SQLite/MCP backends. |
