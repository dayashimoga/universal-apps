# TokenPilot Extension — Local-First AI Context & Prompt Efficiency

**TokenPilot** is a 100% local-first development intelligence and token-efficiency toolkit for **Antigravity IDE** and **VS Code**.

---

## How TokenPilot Actually Saves Tokens

1. **Minimal Context Packing (`>=45%` context reduction — primary savings):**
   - Uses local **Tree-sitter AST parsing**, **SQLite FTS5 BM25**, **local hashed n-gram TF-IDF vectors**, and a **1-hop dependency graph** to retrieve **exact symbol line spans and neighbors** inside a strict `token_budget` instead of feeding whole files into AI prompts.
   - Use **right-click → `TokenPilot: Build Minimal Context Pack for Selection`** (copies ready-to-paste compact context to your clipboard) or register the **16-tool MCP server** (`TokenPilot: Setup Antigravity / VS Code MCP Server`) so your AI agent calls `tp_context_pack`, `tp_search`, and `tp_impact` before reading full files.
2. **Deterministic Prompt Optimization & Retention Guard (`Prompt Workbench`):**
   - Measures exact BPE token counts via **`tiktoken-rs`** (`gpt-4o`, `claude`, `gemini` / `cl100k_base`), extracts requirements/constraints/exclusions, strips conversational filler across `conservative`, `balanced`, and `aggressive` modes, and guarantees code fences, backticks, numbers, and exclusions are preserved.
3. **Graph-Linked Intelligence, Memory & Analytics (`6 Workbench Tabs`):**
   - **Graph:** Force-directed dependency & requirement traceability graph with inline syntax inspector.
   - **Prompt:** Pre-submit multi-model gauges, LCS inline diff, locked literals, and minimal Context+Prompt bundles.
   - **Intelligence:** Symbol explanations, reverse-dependency blast radius, RCA, architecture/safety review, and minimal focused test selection.
   - **Memory & Context:** SHA-256 freshness-verified project memory and live anti-stale context slices.
   - **Analytics:** Strictly separates **estimated savings** from **measured provider tokens** (with optional local Ollama bridge).

---

## Zero-Config Startup & Quick Actions

- **Auto-Discovery:** Automatically detects workspace `tokenpilot(.exe)` builds, PATH binaries, or your running local daemon (`http://127.0.0.1:4173/rpc` via `tokenpilot serve --port 4173`).
- **Clickable Sidebar (`TokenPilot: Index & Core Status`):** Click any status or action row—or use the panel toolbar icons—to run Health Check, Index Workspace, Open Workbench, Pack Context, or Setup MCP (`tokenpilot mcp`).
- **Editor Right-Click Menu:** Select any symbol or prompt text in an editor → right-click → **`Build Minimal Context Pack`** or **`Capture Editor Selection into Prompt Workbench`**.
