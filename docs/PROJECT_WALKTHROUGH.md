# Universal Apps (`universal-apps`) — Comprehensive Project Walkthrough

> **Canonical HEAD:** `413148d` on `main` (`https://github.com/dayashimoga/universal-apps`)  
> **Snapshot Date:** 2026-12-20  
> **Tracked Files:** `384` total (`apps/chrono/`: `187`, `apps/tokenpilot/`: `80`, `apps/road-rush/`: `44`, `platform/`: `12`, plus governance, docs, agents & CI)  
> **Stage Status:** Stages `0–15` (`46` unique subphases) complete + post-V2 CI/artifact & TokenPilot `v0.1.1`/`v0.1.2` hardening merged and green  
> **Requirements:** `44 / 44` (`RR-01..10`, `CH-01..12`, `TP-01..09`, `UX-01..02`, `PLT-01..04`) marked `VERIFIED` in [REQUIREMENT_TRACEABILITY.md](REQUIREMENT_TRACEABILITY.md)  
> **Audit Reference:** [V2_AUDIT_REPORT.md](V2_AUDIT_REPORT.md) · **Status Ledger:** [PROJECT_STATUS.md](PROJECT_STATUS.md) · **Backlog:** [TODO.md](../TODO.md) · **History:** [CHANGELOG.md](../CHANGELOG.md)

---

## 1. Executive Summary & Monorepo Topology

`universal-apps` is a multi-application monorepo engineered with strict vertical isolation between three independent products, governed by a shared engineering contract, automated security/coverage gates, AI agent tooling, and loop-safe `git subtree split` publishing to standalone GitHub repositories.

```mermaid
flowchart LR
    Mono["universal-apps (main @ 413148d)"] --> TP["apps/tokenpilot/ (80 files)"]
    Mono --> RR["apps/road-rush/ (44 files)"]
    Mono --> CH["apps/chrono/ (187 files)"]
    Mono --> PLT["platform/ + engineering/ + .agents/"]
    Mono --> CI[".github/workflows/ (7 workflows)"]

    CI --> Pub["repository-publisher (git subtree split)"]
    Pub --> STP["dayashimoga/tokenpilot (e954ccd)"]
    Pub --> SRR["dayashimoga/road-rush (939d5dd)"]
    Pub --> SCH["dayashimoga/chrono (88c54de)"]
```

### Core Isolation Invariants
- **Zero Cross-App Dependencies:** `apps/tokenpilot/`, `apps/road-rush/`, and `apps/chrono/` share no runtime packages, imports, or lockfiles. Each app carries its own `VERSION` file, `README.md`, `CHANGELOG.md`, `docs/`, lockfiles, test suites, and standalone `.github/workflows/ci.yml`.
- **Loop-Safe Subtree Publishing (`PLT-02`):** `platform/repository-publisher/publisher.py` compares each app's `HEAD:apps/<id>` Git tree SHA against the remote branch's tree SHA. Identical trees return `"status": "skipped-unchanged"` cleanly instead of creating empty commits or publish loops.
- **No Exposed Secrets / Zero Known Advisories:** `tooling/secret_scan.py` reports `0` findings across the repo; `cargo audit` and `pnpm audit --prod` report `0` vulnerabilities across both Rust workspaces and TokenPilot's production npm graph.

### Directory Map (Top-Level)
| Path | Purpose |
|---|---|
| `apps/tokenpilot/` | Local-first AI dev efficiency platform (Rust core + CLI + daemon + stdio MCP + VS Code/Antigravity extension + Svelte 5 UI) |
| `apps/road-rush/` | Futuristic 3D arcade highway avoidance game (Godot 4.3, pure GDScript, decoupled 60 Hz sim + PBR `Node3D` renderer) |
| `apps/chrono/` | Multi-platform calendar & date-intelligence suite (Flutter + Rust `chrono-core` using `jiff` `1.1.0` & `rusqlite` `0.43`) |
| `platform/` | Config-driven registry, app scaffolder, build/test orchestrators, subtree publisher, and pytest suite (`15/15` tests) |
| `engineering/` | Binding contract, coding standards, token-efficiency guide, security policy, and release policy |
| `agents/` & `.agents/` | 13 specialized subagent role specs, 11 Antigravity skills, and the `appsuite-eng` plugin (`PreToolUse` safety hook) |
| `tooling/` | `secret_scan.py` and append-only `token_ledger.jsonl` |
| `docs/` | PRDs, architecture specs, ADRs (`ADR-0001..0003`), audit report, traceability matrix, walkthrough, and guides |
| `.github/workflows/` | Master CI, platform CI, per-app CI/release workflows, subtree publisher, and tagged release workflow |

---

## 2. Complete Development History (Stages 0–15 + Post-V2 Hardening)

| Phase / Range | Key Commits | What Was Delivered |
|---|---|---|
| **Stage 0 — Engineering Foundation** (`S0-P0.1..P0.5`, 9 subphases) | `5a0b678` → `e30f1f6` | Repo skeleton, ADRs, engineering contract, `AGENTS.md`, 13-role roster, 11 skills, `appsuite-eng` plugin + safety hook, `app-registry`, `app-scaffolder`, build/test orchestrators, `repository-publisher`, `secret_scan.py`, 4 public GitHub repos, 6 live CI workflows, and `dummy-probe` scaffolding roundtrip. |
| **Stages 1–3 — TokenPilot V1** (`S1..S3`, 8 subphases) | `635d838` → `f07b063` | PRDs/UI specs, Rust `tp-core`/`tp-cli`, Tree-sitter AST + SQLite/FTS5 indexer, knowledge graph & hybrid context packer, persistent memory, `tiktoken-rs` prompt extraction/compression/audit, analytics/privacy/secret redactor, dev-intelligence engine (`intel.rs`), 16-tool `tp-mcp` schema, Svelte 5 workbench, and `.vsix` packaging. |
| **Stages 4–6 — Road Rush V1** (`S4-P4.1..P4.2`) | `42516aa`, `6b086e7` | Godot 4.3 project, decoupled 60 Hz simulation, fair-corridor traffic generator (`10,200`-tick invariant), input normalizer, 5 modes + Boss Escape, 4 vehicles + 5 upgrades, procedural SFX + haptics, ghost replay, SHA-256 tamper-evident saves, and 20/20 GUT tests. |
| **Stages 7–9 — Chrono V1** (`S7-P7.1..P7.2`) | `1471c1c`, `9b28c80` | Flutter multi-platform app + Rust `chrono-core`/`chrono-cli`, strict `CalendarDelta` vs `ExactDuration`, multi-calendars (ISO/Julian/Hijri/Hebrew/Lunar), IANA DST, workdays, patterns, RFC 5545 RRULE/ICS, `rusqlite` store, 9 views, 8 themes, calculators, TZ planner, and Web release build. |
| **Stage 10 — V1 Ecosystem Audit** (`S10-P10.1`) | `67adc7e` | Cross-app isolation audit, CI runner fixes, standalone dry-run, and V1 gap analysis identifying P0/P1/P2 items for V2. |
| **Stage 11 — V2 Hardening & CI Gates** (`S11-P11.1`, 3 subphases) | `232d166` → `44ed6d2` | Fixed `RUSTSEC-2026-0459` (`rusqlite` `0.32 → 0.43` / `libsqlite3-sys` `0.40`), migrated Chrono timezone math to `jiff` `1.1.0` (`ADR-0003`), added CI `cargo audit`/`pnpm audit --prod`/`>90%` coverage/`gdlint` gates, and added standalone `.github/workflows/ci.yml` templates + scaffolder support. |
| **Stage 12 — TokenPilot V2** (`S12-P12.1..P12.2`, 6 subphases) | `e45e86c` → `eafbe40` | `axum 0.8` HTTP/WS `tokenpilot serve` daemon, dual-transport `bridge.ts`, debounced `FileSystemWatcher`, worktree-safe Git hook installer, local TF-IDF `semantic.rs` vectors (`>=45%` context reduction benchmark), 60 FPS `KnowledgeGraphCanvas`, nested Folder Explorer, syntax-highlighted Slide-Over Inspector, upgraded `PromptWorkbench`, graph-linked `IntelligencePanel`, opt-in Ollama/remote `provider.rs`, SVG `AnalyticsPanel`, and Playwright E2E. |
| **Stage 13 — Road Rush V2** (`S13-P13.1..P13.2`, 6 subphases) | `24d9dcb` → `22343f6` | Decoupled `Node3D` PBR renderer (`RRRendererBridge3D`, `wet_asphalt.gdshader`, ACES + Bloom + Fog), `RRVehicleFactory3D` (7 multi-part 3D vehicles + spinning wheels + headlights + VTOL Boss), `RREnvironmentDirector3D` (3 biomes + `GPUParticles3D` rain/spray + flash-gated lightning), `RRFxDirector3D` (roll/pitch, `ImmediateMesh` ribbons, `0.35x` slow-mo), 5-sector Levels / Dual Control / Neon Slalom / Boss laser / Tutorial, neon HUD + radial speedometer, 3D Turntable Garage, and RPM synth SFX. |
| **Stage 14 — Chrono V2** (`S14-P14.1..P14.2`, 6 subphases) | `17f98e3` → `b27bd65` | Live UTF-8 `package:ffi` marshaling, cross-platform persistent `ChronoStorageBackend` (`sqlite-ffi`/`json-file`/`web-localstorage`), full RFC 5545 `RRULE`/`EXDATE`/`RDATE`, `ChronoNlParser`, rich `EventEditorSheet`, 6 Holiday Packs (`US`/`IN`/`UK`/`EU`/`JP`/`ISO`), reminder banner queue, `.ics`/`.json`/`.csv` file I/O, opt-in `CalDavSyncEngine`, 8 WCAG AA (`>=4.5:1`) atmospheric themes with `BackdropFilter` glass panels, responsive 3-pane Calendar + `MoonPhasePainter`, DST/Weekday/Moon charts, and 24h `WorldTimezoneHeatmapCard`. |
| **Stage 15 — V2 Audit, Live CI & Subtree Sync** (`S15-P15.1`, 2 subphases) | `6bd6677` → `0665151` | Full audit (`V2_AUDIT_REPORT.md`), boosted Linux LLVM coverage headroom (Chrono Rust `92.23%`, TokenPilot Rust `91.97%`, Chrono Dart `92.01%`), compiled `libchrono_core.so` prior to Flutter coverage in CI, fixed standalone TokenPilot `pnpm run package` flag, proved all monorepo + standalone CI runs green, and published V2 subtrees with `skipped-unchanged` idempotency. |
| **Post-V2 CI & Artifact Fix** | `b1b0ea7`, `e2a6e07`, `479811e` | Fixed `ci-master.yml` so `main` pushes build **all 3 apps** (PRs diff against `origin/<base_ref>...HEAD`), copied packaged `tokenpilot.vsix` into `dist/tokenpilot-vscode-extension/`, added `download-artifact@v4` attachment in `release-apps.yml`, and added standalone artifact uploads across all 3 `apps/*/.github/workflows/ci.yml`. |
| **Post-V2 TokenPilot MCP & UX Overhaul (`v0.1.1` / `v0.1.2`)** | `17d355c`, `45fbc25`, `413148d` | Added native `tokenpilot mcp` Rust stdio server + Node `tp-mcp/dist/index.js` bin (16 tools), clickable sidebar/toolbar/`viewsWelcome`/`editor/context` menus, binary auto-discovery + `:4173` HTTP daemon fallback, Antigravity `mcp_config.json` setup helper, complete extension `README.md`, hardened Windows `StdioRpcClient` stream lifecycle, fixed `IndexStatusSummary` (`files_total`/`symbols_total`/`edges_total`), eliminated Graph hover flicker, added Scope folder filter + `1..6` workflow tabs + `"How It Saves"` guide, fixed global dark form CSS, and upgraded `prompt.rs` grammar/doublet/run-on compression + `AI Rewrite (Ollama)`. |

> **Token Ledger Summary (`tooling/token_ledger.jsonl`):** `48` appended rows covering `46` unique subphases (`~526,700` estimated tokens total; `measurement_mode: "estimated"`). Note: `S13-P13.1-SP13.1.1` and `S13-P13.1-SP13.1.2` were each appended twice historically.

---

## 3. Platform, Governance & AI Engineering System

### Governance & Policies
- [ENGINEERING_CONTRACT.md](../engineering/contracts/ENGINEERING_CONTRACT.md): Prohibits placeholders, hardcoded mock data posing as computed output, dead controls, swallowed errors, exposed secrets, and unverified claims.
- [STANDARDS.md](../engineering/standards/STANDARDS.md), [SECURITY.md](../engineering/security/SECURITY.md), [RELEASE_POLICY.md](../engineering/release/RELEASE_POLICY.md), [TOKEN_EFFICIENCY_GUIDE.md](../engineering/standards/TOKEN_EFFICIENCY_GUIDE.md).
- ADRs: [ADR-0001](adr/ADR-0001-monorepo-and-subtree-publishing.md) (monorepo + subtree publishing), [ADR-0002](adr/ADR-0002-tech-stack-selection.md) (stack choices), [ADR-0003](adr/ADR-0003-chrono-tz-modernization.md) (`chrono`/`chrono-tz` → `jiff` migration).

### Agent & Skill Infrastructure
- **Roster (`agents/ROSTER.md`, `agents/roster.json`):** 13 specialized subagent role specs defining explicit file ownership boundaries.
- **Skills (`.agents/skills/*/SKILL.md`, 11 skills):** `requirements-engineering`, `architecture-design`, `app-implementation`, `ui-ux-design`, `testing-qa`, `security-audit`, `performance-engineering`, `documentation-sync`, `github-actions-ci`, `release-engineering`, `token-efficient-dev`.
- **Local Plugin (`.agents/plugins/appsuite-eng/`):** Bundles `plugin.json`, `hooks.json`, `rules/AGENTS.md`, `scripts/safety_gate.py` (`PreToolUse` hook emitting `allow`/`ask`/`deny`), and `scripts/test_safety_gate.py`.

### Platform Tooling (`platform/` & `tooling/`)
| Module | Responsibility |
|---|---|
| `platform/app-registry/registry.json` & `registry.schema.json` | Single source of truth for enabled apps, stacks, paths, standalone repo names, platforms, and commands |
| `platform/app-registry/validator.py` | Validates schema/isolation invariants and provides `--detect` path-to-app CI mapping |
| `platform/app-scaffolder/scaffolder.py` | Generates conforming isolated app skeletons (including standalone `.github/workflows/ci.yml`) |
| `platform/build-orchestrator/build_orchestrator.py` | Registry-driven cross-app build planning & execution wrapper |
| `platform/test-orchestrator/test_orchestrator.py` | Registry-driven test/coverage gate runner |
| `platform/repository-publisher/publisher.py` | Idempotent `git subtree split` + tree-SHA comparison publisher (`--owner`, `--app`, `--branch`, `--execute`) |
| `platform/tests/` | 3 pytest suites (`15/15` passing, covering registry/scaffolder, orchestrators/publisher with real bare-git subtree tests, and workflow YAML/permission invariants) |
| `tooling/secret_scan.py` | Pattern-based credential scanner (`github_token`, AWS keys, API tokens, PEM headers) — `{"ok": true, "findings": []}` |

---

## 4. Deep-Dive: TokenPilot (`apps/tokenpilot/`, `80` Tracked Files)

**Purpose:** 100% local-first AI development efficiency platform combining AST indexing, dependency/requirement graphs, token-budgeted context packing, deterministic prompt optimization, dev-intelligence analysis, persistent project memory, and measured/estimated token analytics.

```mermaid
flowchart TB
    subgraph Rust["Rust Workspace (crates/)"]
        Core["tp-core (13 modules): walker, parser, store, graph, semantic, retrieval, memory, tokenizer, prompt, analytics, provider, intel, lib"]
        CLI["tp-cli (tokenpilot binary): CLI, serve (axum HTTP/WS), mcp (stdio), hooks, --stdio-rpc"]
        CLI --> Core
    end
    subgraph TS["pnpm Workspace (packages/)"]
        Ext["tp-extension (v0.1.2): clickable sidebar, auto-discovery, HTTP fallback, watcher, menus"]
        Web["tp-webview (Svelte 5): 6-tab Workbench + Force Canvas Graph"]
        MCP["tp-mcp (Node bin): 16-tool stdio wrapper"]
    end
    Ext --> CLI
    Ext --> Web
    MCP --> CLI
    Web -. "VS Code postMessage OR HTTP/WS :4173" .-> CLI
```

### Rust Core (`crates/tp-core/src/`)
| File | Key Capabilities |
|---|---|
| `walker.rs` & `parser.rs` | `.gitignore`-respecting file walker (skips binary/oversized files, flags test files) + Tree-sitter AST extractor (Rust, TS, JS, Python) pulling functions/structs/classes, imports, calls, and requirement IDs. |
| `store.rs` | `rusqlite` `0.43` (bundled SQLite) with SHA-256 incremental invalidation, FTS5 BM25 symbol search, `semantic_vectors`/`semantic_idf`, `memories`, `prompt_audit`, `usage_events`, and `privacy_settings`. |
| `graph.rs` | Builds dependency + requirement traceability graph (`files`, `symbols`, `tests`, `requirements`, `imports`, `calls`, `defines`, `traces`). |
| `semantic.rs` | Deterministic local n-gram TF-IDF sparse vector index (no cloud embeddings required). |
| `retrieval.rs` | 4-signal hybrid `context.pack` (Exact AST + FTS5 + TF-IDF cosine + Graph centrality), deduplicated, budget-capped, with live-disk SHA-256 anti-stale reload and savings % vs. raw workspace estimate. |
| `memory.rs` | Versioned project memory CRUD (`architecture`, `decision`, `contract`, `bug`, `summary`) with live SHA-256 source-file freshness checks. |
| `tokenizer.rs` & `prompt.rs` | `tiktoken-rs` BPE counting (`o200k_base` exact for `gpt-4o`, `cl100k_base`/calibrated for others), 7-category spec extractor, grammar/contraction cleanup (`dont` → `don't`, etc.), doublet/filler removal, run-on clause bullet structuring, 3 compression modes (`conservative`/`balanced`/`aggressive`), literal retention verification, safe fallback, and SQLite audit history. |
| `analytics.rs` & `provider.rs` | Strictly separates `measured_provider` vs. `estimated_local` telemetry, enforces `local_only` and `daily_token_budget`, masks secrets (`ghp_`/`sk-`/`AKIA`/PEM). `provider.rs` (`ureq 3.5.2`) allows loopback Ollama (`127.0.0.1`/`localhost`) even in `local_only` mode while blocking remote URLs unless explicitly opted in. |
| `intel.rs` | `explain_symbol`, `analyze_change_impact` (blast radius), `investigate_bug` (RCA + issue memory), `review_and_drift_check`, `select_focused_tests`, `decompose_task`, `list_prompt_templates`, `recommend_model_route`. |
| `lib.rs` | Central JSON-RPC 2.0 dispatcher (including sandboxed `workspace.read_file` line slicing). |

### CLI, Daemon & Dual Stdio MCP (`crates/tp-cli/src/` & `packages/tp-mcp/`)
- `main.rs`: Subcommands `health`, `index`, `status`, `search`, `graph`, `trace`, `context`, `optimize`, `prompt-audit`, `analytics`, `redact`, `explain`, `impact`, `review`, `select-tests`, `hooks`, `serve`, `mcp`, `--stdio-rpc`, `--version`.
- `server.rs`: `axum 0.8` HTTP/WebSocket daemon (`http://127.0.0.1:4173`, `ws://127.0.0.1:4173/rpc`) with loopback-only guard under `local_only` and static Webview serving.
- `hooks.rs`: Worktree-aware `post-commit` / `post-checkout` Git hook installer preserving custom user hooks inside delimited blocks.
- `mcp.rs` & `packages/tp-mcp/src/index.ts`: Two working stdio MCP server entrypoints exposing **16 tools** (`tp_health`, `tp_search`, `tp_graph`, `tp_trace`, `tp_context_pack`, `tp_memory_put`, `tp_memory_list`, `tp_optimize_prompt`, `tp_explain`, `tp_impact`, `tp_rca`, `tp_review`, `tp_select_tests`, `tp_decompose`, `tp_templates`, `tp_route_model`).

### Extension Host (`packages/tp-extension/`, `v0.1.2`)
- **Zero-Config Connection (`rpcClient.ts`):** `resolveCoreBinaryPath` searches `tokenpilot.coreBinaryPath` → bundled `bin/` → workspace `crates/target/{release,debug}` → `PATH`. `CoreClientManager` guards Windows stream teardown (`kill EINVAL` / stale exit listeners / `ENOENT`) and falls back transparently to `tokenpilot.daemonUrl` (`http://127.0.0.1:4173/rpc`).
- **Clickable IDE UX (`extension.ts`, `package.json`, `README.md`):** Every sidebar row is clickable (`Core Health`, `Privacy`, `Indexed files/symbols/edges`, `Open Knowledge Workbench`, `Pack Minimal Context from Selection`, `Setup Antigravity / VS Code MCP`), plus `view/title` icons, `viewsWelcome` quick actions, `editor/context` right-click menu actions, debounced `FileSystemWatcher` (`watchCoordinator.ts`), and one-click registration into `~/.gemini/antigravity/mcp_config.json`.
- **Packaged Artifact:** Local `apps/tokenpilot/packages/tp-extension/tokenpilot.vsix` (`77,895` bytes; CI artifact `77,936` bytes).

### Webview Workbench (`packages/tp-webview/`, Svelte 5)
Numbered workflow navigation with a dismissible 3-step **"How It Saves"** guide and uniform `#151c2c` obsidian form styling (`:global(...)`):
1. **Repo Map (`KnowledgeGraphCanvas.svelte`, `forceGraph.ts`, `fileTree.ts`, `syntaxHighlight.ts`):** On-demand redraws (zero hover strobe flicker), module-only default (`showSymbols = false`), **Scope folder selector** (`Whole Repo`, `apps/tokenpilot`, `apps/chrono`, `apps/road-rush`, etc.), collapsible overlay Explorer (<780px), zoom/fit/re-layout controls + minimap, and Slide-Over Syntax Inspector with **`Pack Context`**.
2. **Prompt Optimizer (`PromptWorkbench.svelte`, `promptDiff.ts`):** Side-by-side & word-level LCS inline diff, multi-model cost/token gauges (`GPT-4o`, `Claude Sonnet`, `Gemini Pro`, `Ollama`), lock chips with pin/re-inject, one-click `Optimize + Minimal Repo Context Pack` bundle export, and optional **`AI Rewrite (Ollama)`**.
3. **Context Packer (`App.svelte`):** Budget slider (`300–6000` tok), semantic hit count, dedup count, stale live-reload badges, raw-vs-packed savings %.
4. **Impact & Review (`IntelligencePanel.svelte`, `graphOverlay.ts`):** Explain, Blast-Radius & focused tests, RCA, Security/Drift Review, Model Router, Decomposer & Templates — linked directly to graph illumination halos (`#F43F5E`).
5. **Memory:** Category filter, add/delete decisions linked to source files, SHA-256 staleness alerts.
6. **Analytics & Privacy (`AnalyticsPanel.svelte`, `analyticsCharts.ts`):** SVG Grouped Bar Chart, Telemetry Distribution Donut, budget progress bar, local Ollama probe/execute bridge, privacy policy controls, and secret redactor test box.

### Honest Assessment: How TokenPilot Actually Saves Tokens
- **Primary Savings — Context Packing (`>=45%`+ real reduction):** Calling `context.pack` (manually or via MCP `tp_context_pack`) sends only AST symbol spans + 1-hop neighbors + semantic matches instead of full multi-file reads.
- **Secondary Savings — Deterministic Prompt Optimization:** Tested on a verbose `684`-char / `132`-tok prompt (`o200k_base`), Balanced trimmed **`132 → 108 tok (-18.2%)`** and Aggressive trimmed **`134 → 106 tok (-20.9%)`** on `gemini-pro` into clean bullets while preserving literals. Terse prompts intentionally see ~`0%` change (safe fallback). Full neural prose rewriting requires optional local Ollama (`AI Rewrite`).
- **Passive IDE Turns:** Extensions cannot silently intercept Antigravity's built-in chat or `read_file` tool calls; agents only save automatically once **MCP (`tokenpilot mcp`) is registered** and instructed to query `tp_context_pack` / `tp_impact` first.

### Verified Metrics (`413148d`)
- **Rust (`crates/`):** `35/35` tests passing, **`91.96%`** `cargo llvm-cov` line coverage, `cargo clippy --all-targets -- -D warnings` clean, `cargo audit` `0` advisories (`164` crates).
- **TypeScript / Svelte:** `20/20` Vitest tests (`7/7` files), `pnpm lint` (`tsc --noEmit`) clean, `pnpm audit --prod` `0` vulnerabilities, Playwright Chrome E2E (`E2E_ERRORS: []`).

---

## 5. Deep-Dive: Road Rush (`apps/road-rush/`, `44` Tracked Files)

**Purpose:** Futuristic high-speed 3D arcade highway avoidance game built in Godot 4.3 (pure GDScript) with strict simulation/rendering separation.

```mermaid
flowchart LR
    Input["input_normalizer.gd (keys, touch, swipe, gamepad)"] --> Sim["60 Hz Simulation Core (src/sim/)"]
    Sim --> Modes["modes.gd (Endless, 5-Sector Levels, Dual Control, Slalom, Time Trial, Daily, Boss Escape)"]
    Sim --> Fair["traffic_gen.gd (Provably fair corridor invariant)"]
    Sim --> Garage["garage.gd (4 vehicles, 5 upgrades, pickups)"]
    Sim --> Replay["replay.gd + save_store.gd (SHA-256 envelope)"]
    Sim --> Bridge["renderer_bridge.gd"]
    Bridge --> R3D["renderer_bridge_3d.gd (Node3D PBR + ACES/Bloom)"]
    R3D --> Sh["wet_asphalt.gdshader + vehicle_factory_3d.gd + environment_director_3d.gd + fx_director_3d.gd"]
    Sim --> Audio["sfx_engine.gd (continuous RPM synth + haptics)"]
    Sim --> UI["hud_controller.gd + hud_theme.gd (StyleBoxFlat neon HUD + radial speedo)"]
```

### Module Breakdown
- **Simulation (`src/sim/`):** `game_config.gd`, `prng.gd` (`RRSeededRng`), `vehicle_state.gd`, `collision.gd` (swept-AABB preventing boost tunneling + near-miss halo), `traffic_gen.gd` (verified over `10,200` ticks across 3 seeds — zero impassable walls), `simulation.gd`, `modes.gd` (5-sector `Levels`, mirrored escort wingman + tether `Dual Control`, `Neon Slalom` combo gates, `Time Trial`, `Daily`, `Boss Escape` with telegraphed plasma lock beams + onboarding tutorial), `garage.gd` (4 unlockable vehicles: `crimson_viper`, `cyan_phantom`, `emerald_apex`, `gold_valkyrie` + 5 upgrades), `replay.gd` (ghost racer).
- **3D PBR Rendering (`src/render/`):**
  - `renderer_bridge_3d.gd`: Real Godot 4 `Node3D` highway behind `renderer_bridge.gd`, ACES tonemap + Glow/Bloom + exponential fog `WorldEnvironment`, `ChaseCamera3D`, spring body roll/pitch, camera horizon tilt, live 3D rotating Turntable Garage showroom.
  - `shaders/wet_asphalt.gdshader`: Procedural wet asphalt puddles, micro-grain, and neon lane reflections.
  - `vehicle_factory_3d.gd` (`RRVehicleFactory3D`): 7 multi-part procedural 3D archetypes (supercar, coupe, sedan, semi-truck cab+trailer, transit bus, superbike, VTOL Boss Juggernaut) with spinning wheels, `SpotLight3D`/cone headlights, and brake flares.
  - `environment_director_3d.gd` (`RREnvironmentDirector3D`): 3 seamless biomes (`Synthwave Canyon`, `Cyber Metropolis` with hologram gantries, `Storm Overpass`), `GPUParticles3D` slanting rain & tire spray, `reduced_flash`-gated lightning.
  - `fx_director_3d.gd` (`RRFxDirector3D`): `ImmediateMesh` curved neon ribbons, near-miss sparks, shield shatter, crash debris, peripheral speed lines, plus `0.35x` near-miss slow-mo punch in `main.gd`.
- **Input, Audio, Persistence & HUD:** `input_normalizer.gd`, `sfx_engine.gd` (procedural `AudioStreamGenerator` dual-harmonic engine-RPM synthesizer + haptics), `save_store.gd` (`user://` JSON wrapped in SHA-256 tamper-rejection envelope), `hud_controller.gd` & `hud_theme.gd` (neon `StyleBoxFlat`, radial speedometer, floating popups, colorblind palettes, reduced-shake/flash toggles).
- **Verified Tests (`tests/`):** `8/8` GUT suites (`28/28` tests, `283` assertions: fair traffic, garage/pickups, input normalizer, modes & boss, physics & collision, 3D renderer, replay & save store, simulation loop), `gdlint` clean (`0` issues), GTX 1650 Ti GPU captures verified (`GPU_EXIT=0`).

---

## 6. Deep-Dive: Chrono (`apps/chrono/`, `187` Tracked Files)

**Purpose:** Cross-platform calendar, multi-calendar converter, DST-exact date calculator, and privacy-first productivity suite across Web, Linux, Windows, macOS, Android, and iOS.

```mermaid
flowchart TB
    UI["Flutter UI (lib/main.dart + features/)"] --> Views["9 Calendar Views + 3-Pane Adaptive Layout (calendar_views, calendar_sidebars, moon_phase_painter)"]
    UI --> Calc["Intelligence & Calculators (intelligence_views, intelligence_charts: DST/Weekday/Moon)"]
    UI --> Plan["Planner & Studio (planner_and_studio, event_editor_sheet, timezone_heatmap 24h Golden Hour)"]
    UI --> Theme["8 WCAG AA Themes (chrono_themes, chrono_surfaces: gradients + BackdropFilter glass)"]
    UI --> Repo["chrono_repository.dart + nl_parser + holiday_packs + reminder_queue + rrule_engine"]
    Repo --> FFI["chrono_ffi*.dart (UTF-8 package:ffi native / pure-Dart web stub)"]
    Repo --> Store["chrono_storage*.dart (sqlite-ffi / json-file fallback / web localStorage)"]
    Repo --> IO["chrono_file_io*.dart (.ics/.json/.csv) + caldav_adapter*.dart (opt-in)"]
    FFI --> RustCore["Rust chrono-core (jiff 1.1.0 + rusqlite 0.43 + C-ABI FFI)"]
    Store --> RustCore
```

### Rust Date Engine (`rust/chrono-core/src/` & `rust/chrono-cli/`)
- `types.rs` & `arithmetic.rs`: Strict type-level separation of `CalendarDelta` (years/months/days) vs. `ExactDuration` (SI seconds), 4/100/400 proleptic leap rules, `MonthEndPolicy` (`Clamp`/`Overflow`/`PreserveEndOfMonth`), `Feb29Policy` (`ClampFeb28`/`RollMar01`/`StrictError`), fiscal/academic periods.
- `calendars.rs`: Proleptic Gregorian ↔ JDN (`-9999..+9999`), ISO-8601 week numbering, Julian historical Oct 1582 reform cutover, Tabular Islamic (Hijri), Hebrew (Molad Tishri + Dechiyot), Lunar synodic phase approximation (`is_approximate: true`).
- `tz.rs`, `workdays.rs`, `patterns.rs`: IANA TZDB powered by **`jiff` `1.1.0`** (DST spring-forward gap & fall-back fold resolution), custom weekend sets, fixed/observed/nth-weekday/exact holidays, Friday-13th finder, matching calendar years, weekday distribution, milestones.
- `rrule.rs`, `ics.rs`, `store.rs`, `lib.rs`: RFC 5545 `RRULE`/`EXDATE`/`RDATE`, `VCALENDAR`/`VEVENT` roundtrip, `rusqlite` `0.43` SQLite store (`preferences`, `meta_json`, `hour`, `rdates`), JSON dispatcher, C-ABI FFI (`chrono_dispatch_json` / `chrono_free_string`).

### Flutter Multi-Platform App (`lib/`)
- **Core Parity & FFI (`lib/core/`):** Live UTF-8 `package:ffi` (`chrono_ffi_native.dart`) with pure-Dart parity (`date_math.dart`, `chrono_ffi_stub.dart`), `ChronoRRuleEngine`, `ChronoNlParser` (relative/explicit dates, times/durations, recurrences, `#category`, `@location`, `!reminder`), `ChronoHolidayPacks` (`US`, `IN`, `UK`, `EU`, `JP`, `ISO`), `ChronoReminderEngine` + in-app alert banner.
- **Persistence & Sync (`lib/data/`):** Cross-platform `ChronoStorageBackend` (`sqlite-ffi`, atomic `json-file` fallback, `window.localStorage` on Web), `ChronoFileService` (`.ics`/`.json`/`.csv` IO + Web Blob), opt-in `CalDavSyncEngine` (`idle`/`connecting`/`success`/`offline`/`error`, transient password never persisted).
- **8-Theme Visual System & Adaptive Views (`lib/theme/`, `lib/features/`):**
  - `Aurora`, `Glass`, `Neon`, `Minimal`, `Nature`, `Pastel`, `Dark Pro`, `Classic` — multi-stop atmospheric gradients, `BackdropFilter` `ChronoGlassPanel`, tabular numerals, WCAG 2.1 AA `>=4.5:1` contrast verified across all 8 themes.
  - Responsive 3-pane Desktop (`1440x900`) & collapsible Mobile/Tablet (`800x600`/`390x844`) Calendar (`CalendarLeftSidebar`, zero-cutoff proportional 6-row Month grid with multi-day spanning bars, Day/Week crimson `current-time-line` + slot quick-create, `CalendarDayInspector` with `MoonPhasePainter` & multi-calendar badges).
  - Constrained rich `EventEditorSheet`, `DstTimelineDiagramCard`, `WeekdayDistributionChart`, `ChronoMoonDialCard`, and interactive 24h `WorldTimezoneHeatmapCard` (`Golden Hour` overlap detection).

### Verified Metrics
- **Rust (`rust/`):** `7/7` tests (`6` reference vectors + `1` CLI), **`92.23%`** `cargo llvm-cov`, `cargo clippy -- -D warnings` clean, `cargo audit` `0` advisories (`40` crates).
- **Flutter / Dart:** `flutter analyze` clean, `11/11` tests passing (**`92.01%`** Dart LCOV `2754/2993`, zero RenderFlex overflows across `1440x900`, `800x600`, `390x844`), `flutter build web --release` clean, headless Chrome E2E (`E2E_ERRORS: []`).

---

## 7. CI/CD Workflows, Standalone Repos & Live Artifacts

### Monorepo Workflows (`.github/workflows/`)
| Workflow | Triggers & Behavior |
|---|---|
| `ci-master.yml` | Builds **all 3 apps** on `push` to `main`; diffs `origin/<base_ref>...HEAD` on PRs; supports `workflow_dispatch` (`app`, `platforms`, `mode`, `version`, `validation`). |
| `ci-platform.yml` | Runs `platform/tests` pytest + coverage + `secret_scan.py`. |
| `ci-tokenpilot.yml` | Secret scan, `cargo audit`, `llvm-cov >= 90%`, `clippy`, `pnpm audit --prod`, `pnpm test`, `pnpm lint`; packages VSIX (copies `tokenpilot.vsix` into artifact dir) + Linux/Windows/macOS CLI binaries. |
| `ci-road-rush.yml` | Secret scan, `gdlint`, Godot `4.3.0` headless GUT; exports Linux, Windows, macOS, Android APK (JDK 17 + debug keystore), and iOS (`--export-pack` unsigned `.pck` when `APPLE_TEAM_ID` absent). |
| `ci-chrono.yml` | Secret scan, `cargo audit`, `llvm-cov >= 90%`, `clippy`, `cargo build --release` (`libchrono_core.so`), `flutter analyze`, `flutter test --coverage` (`>=90%` LCOV); builds Web, Linux, Windows, macOS, Android APK+AAB, iOS (`--no-codesign`). |
| `publish-standalone.yml` | Runs `repository-publisher/publisher.py` to sync subtrees cleanly. |
| `release-apps.yml` | Triggered on tags (`road-rush-v*`, `chrono-v*`, `tokenpilot-v*`); builds release mode, downloads artifacts (`download-artifact@v4`), and attaches `release-assets/**/*` to GitHub Release. |

### Latest Verified Live CI Runs & Retained Artifacts (Checked 2026-12-20)
| Repo | Run ID | Workflow | Commit | Conclusion | Live Retained Artifacts |
|---|---:|---|---|---|---|
| `dayashimoga/universal-apps` | `47545196088` | `Master All-App CI/CD` | `413148d` | **`success`** | **`15` artifacts** (30-day binary retention, listed below) |
| `dayashimoga/universal-apps` | `47545196095` | `TokenPilot CI & Release` | `413148d` | **`success`** | TokenPilot 4-platform builds |
| `dayashimoga/universal-apps` | `47545196155` | `Publish Standalone Repositories` | `413148d` | **`success`** | Subtree sync job |
| `dayashimoga/tokenpilot` | `47545236141` | `TokenPilot Standalone CI` | `e954ccd` | **`success`** | *(14-day artifact expired; rerun produces `tokenpilot-cli-and-vsix-standalone`)* |
| `dayashimoga/road-rush` | `47515659933` | `Road Rush Standalone CI` | `939d5dd` | **`success`** | *(14-day artifact expired; rerun produces `road-rush-linux-standalone`)* |
| `dayashimoga/chrono` | `47515686768` | `Chrono Standalone CI` | `88c54de` | **`success`** | *(14-day artifact expired; rerun produces `chrono-web-and-ffi-standalone`)* |

**Artifacts live in `Master All-App CI/CD` (`47545196088` @ `413148d`, `15` binary/extension packages):**
- **Chrono (`6`):** `chrono-android-development` (`64,624,268 B`), `chrono-macos-development` (`52,908,286 B`), `chrono-linux-development` (`16,070,354 B`), `chrono-windows-development` (`11,866,123 B`), `chrono-web-development` (`10,783,266 B`), `chrono-ios-development` (`7,206,848 B`)
- **Road Rush (`5`):** `road-rush-macos-development` (`52,000,134 B`), `road-rush-windows-development` (`30,017,405 B`), `road-rush-android-development` (`24,205,302 B`), `road-rush-linux-development` (`23,840,927 B`), `road-rush-ios-development` (`118,059 B`)
- **TokenPilot (`4`):** `tokenpilot-linux-development` (`7,723,091 B`), `tokenpilot-macos-development` (`7,300,267 B`), `tokenpilot-windows-development` (`7,021,639 B`), `tokenpilot-vscode-extension-development` (`77,936 B` including `tokenpilot.vsix`)

---

## 8. Requirement Traceability Summary

All **`44 / 44`** requirements are marked `VERIFIED` in [REQUIREMENT_TRACEABILITY.md](REQUIREMENT_TRACEABILITY.md):
- **Road Rush (`RR-01..RR-10`, 10/10):** 3D PBR/Bloom renderer, multi-input, swept-AABB physics, procedural 3D vehicles & fair traffic, scoring/difficulty, 5 modes/Dual Control/Slalom/Boss, 3D Turntable Garage, 3 biomes + `GPUParticles3D` + SFX, ghost replay + SHA-256 save, a11y + 60 FPS budget.
- **Chrono (`CH-01..CH-12`, 12/12):** Flutter+Rust+FFI+SQLite/Web storage, 9 adaptive views, unlimited past/future nav, multi-calendars, NL parser + rich editor + RRULE/EXDATE, Calendar vs Exact arithmetic, 6 holiday packs + workdays, leap/DST (`jiff`), pattern charts + 24h TZ heatmap, file I/O + reminders + opt-in CalDAV, 8 WCAG AA themes, reference vectors.
- **TokenPilot (`TP-01..TP-09`, 9/9):** Ext/Webview/Rust/CLI/16-tool stdio MCP, prompt capture/extraction, compression/diff/lock chips/Ollama rewrite, live graph + incremental indexer, freshness-aware memory, 4-signal hybrid context packing, dev intelligence + graph overlays, measured/estimated analytics + privacy/budget, local-first defaults.
- **Cross-App UX & Platform (`UX-01..UX-02`, `PLT-01..PLT-04`, 6/6):** Visual design & responsive layouts, a11y/explicit states, registry & scaffolder, loop-safe subtree publisher, master/app/release CI, and >90% coverage + security gates.

---

## 9. Quick-Start: Run, Test & Build Locally

### Platform & Security Checks
```powershell
uv run --project platform pytest platform/tests
uv run --project platform python tooling/secret_scan.py
uv run --project platform python platform/repository-publisher/publisher.py --owner dayashimoga
```

### TokenPilot
```powershell
# Start live daemon + Webview at http://127.0.0.1:4173
apps\tokenpilot\crates\target\release\tokenpilot.exe serve --workspace H:\appsuite --port 4173 --static-dir apps/tokenpilot/packages/tp-webview/dist

# Run Rust & TS suites
Push-Location apps/tokenpilot/crates; cargo clippy --all-targets -- -D warnings; cargo audit; cargo test; Pop-Location
Push-Location apps/tokenpilot; pnpm audit --prod; pnpm test; pnpm lint; pnpm run package; Pop-Location

# Register stdio MCP server (or click "Setup Antigravity / VS Code MCP" in the IDE sidebar)
apps\tokenpilot\crates\target\release\tokenpilot.exe mcp --workspace H:\appsuite
```
Install `apps/tokenpilot/packages/tp-extension/tokenpilot.vsix` (`v0.1.2`) via **Extensions → `...` → Install from VSIX...**, then run **`Developer: Reload Window`**.

### Road Rush
```powershell
# Launch native 3D game window
godot --path apps/road-rush --resolution 1280x720

# Headless lint & GUT tests
Push-Location apps/road-rush; gdlint src/ tests/; godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit; Pop-Location
```

### Chrono
```powershell
# Serve Flutter Web release build at http://127.0.0.1:4174
uv run --no-project python -m http.server 4174 --bind 127.0.0.1 -d apps/chrono/build/web

# Rust & Flutter checks
Push-Location apps/chrono/rust; cargo clippy --all-targets -- -D warnings; cargo audit; cargo test; cargo build --release; Pop-Location
Push-Location apps/chrono; flutter analyze; flutter test --coverage; flutter build web --release; Pop-Location
```

---

## 10. Honest Caveats, Minor Drift & Next Steps

1. **Zero Tagged GitHub Releases Yet:** `release-apps.yml` is wired and tested via YAML checks, but no `road-rush-v*`, `chrono-v*`, or `tokenpilot-v*` tags have been pushed yet (`0` releases on all 4 repos).
2. **Minor Version File Drift:** `apps/tokenpilot/VERSION` (and `road-rush`/`chrono` `VERSION`) remain `0.1.0`, while `apps/tokenpilot/packages/tp-extension/package.json` was bumped to `0.1.2` for clean IDE reloads. Align before cutting `v0.2.0`/`v2.0.0` tags.
3. **TokenPilot `.vsix` Distribution:** The `.vsix` does not bundle platform-specific `tokenpilot(.exe)` binaries; users outside this monorepo either download the matching CLI binary from GitHub Actions artifacts / future Releases or run `tokenpilot serve --port 4173`.
4. **Unsigned Store Builds:** Production Apple/Android/Windows code-signing keys and `STANDALONE_PUBLISH_TOKEN` are intentionally absent from the repo; CI produces unsigned/debug-signed artifacts cleanly until secrets are configured in GitHub Settings.
5. **14-Day Test-Report & Standalone Artifact Retention:** Test-report artifacts and standalone CI artifacts expire after 14 days (binary artifacts on `Master All-App CI/CD` are retained for 30 days).
6. **Ledger Duplicate Lines:** `tooling/token_ledger.jsonl` has `48` lines representing `46` unique subphases because `S13-P13.1-SP13.1.1` and `S13-P13.1-SP13.1.2` were historically appended twice (preserved per append-only rule).
7. **Passive Agent Token Savings:** Antigravity only benefits from `tp_context_pack` automatically once `tokenpilot mcp` is registered in `mcp_config.json` and referenced in workspace rules/prompts.
