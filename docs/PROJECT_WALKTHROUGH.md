# Universal Apps (`universal-apps`) — Comprehensive Project Walkthrough & Gap Analysis

> **Baseline Commit:** `78cf92b` on `main` (`https://github.com/dayashimoga/universal-apps`)  
> **Stage Status:** All planned stages (**Stage 0 – Stage 10**, 23 subphases) complete  
> **Requirements:** `44 / 44` (`RR-01..10`, `CH-01..12`, `TP-01..09`, `UX-01..02`, `PLT-01..04`) marked `VERIFIED` in [REQUIREMENT_TRACEABILITY.md](REQUIREMENT_TRACEABILITY.md)

---

## 1. Repository & Standalone Distribution Topology

`universal-apps` houses three isolated applications under `apps/` plus shared platform, governance, and CI infrastructure, synchronized via history-preserving `git subtree split` into independent GitHub repositories:

| Application / Component | Monorepo Path | Standalone GitHub Repository | Tree SHA / Live Commit | Primary Stack |
|---|---|---|---|---|
| **Universal Apps Monorepo** | Root (`/`) | `dayashimoga/universal-apps` | `78cf92b` | Governance, Platform Tooling & GitHub Actions |
| **TokenPilot** | `apps/tokenpilot/` | `dayashimoga/tokenpilot` | `bab81e92` / `7fd24f1d` | Rust (`tp-core`, `tp-cli`), TypeScript (VS Code/AGY Ext, MCP), Svelte 5, SQLite/FTS5 |
| **Road Rush** | `apps/road-rush/` | `dayashimoga/road-rush` | `d7f895ec` / `73f00c7a` | Godot 4.3 (Pure GDScript), 60 Hz Simulation Core, 2.5D Neon Renderer |
| **Chrono** | `apps/chrono/` | `dayashimoga/chrono` | `2e300d40` / `0c33646e` | Flutter (`web`, desktop, mobile), Rust (`chrono-core`, `chrono-cli`), `rusqlite` |

### Key Isolation & Integrity Invariants
- **Zero Cross-App Imports:** Static scan across `apps/road-rush`, `apps/chrono`, and `apps/tokenpilot` confirmed `0` cross-app runtime dependencies or shared lockfiles.
- **Standalone Link Safety:** All `57` Markdown files pass link checking with `broken=0` and `app_escape=0` (no `apps/<id>` document uses relative links escaping its own subtree root).
- **Loop-Safe Publishing (`PLT-02`):** Second-pass execution of `platform/repository-publisher/publisher.py --owner dayashimoga` against all three standalone remotes returned `"status": "skipped-unchanged"`.

---

## 2. Complete Stage, Phase & Subphase Status Ledger

Source of truth: [TODO.md](../TODO.md), [PROJECT_STATUS.md](PROJECT_STATUS.md), and [token_ledger.jsonl](../tooling/token_ledger.jsonl). *(Token telemetry is recorded as `estimated` where provider API token reporting is unavailable.)*

| Stage | Subphase ID | Objective & Scope | Complexity | Ceiling / Est. Tokens | Commit | Status |
|---|---|---|---|---:|---|---|
| **Stage 0** (Foundation) | `S0-P0.1-SP0.1.1` | Git init, directory skeleton, baseline docs & ADRs | M | 8,000 / ~5,800 | `5a0b678` | `DONE` |
| **Stage 0** | `S0-P0.1-SP0.1.2` | Engineering contract, security policy, test strategy, traceability, token guide | M | 8,000 / ~6,400 | `89cc476` | `DONE` |
| **Stage 0** | `S0-P0.2-SP0.2.1` | Root `AGENTS.md`, `AGENT_GUIDE.md`, 13-role roster & 11 Antigravity skills | L | 14,000 / ~7,200 | `fc5aecf` | `DONE` |
| **Stage 0** | `S0-P0.2-SP0.2.2` | `appsuite-eng` Antigravity plugin, `PreToolUse` safety hook & tests | S | 4,000 / ~3,100 | `40209b8` | `DONE` |
| **Stage 0** | `S0-P0.3-SP0.3.1` | Config-driven `app-registry`, `app-scaffolder`, pytest + hook `decision` fix | M | 8,000 / ~7,600 | `7f596c6` | `DONE` |
| **Stage 0** | `S0-P0.3-SP0.3.2` | Build/test orchestrators, `repository-publisher`, `secret_scan.py` | L | 14,000 / ~9,800 | `a6f7e6e` | `DONE` |
| **Stage 0** | `S0-P0.4-SP0.4.1` | GitHub templates, `BUILD_AND_RELEASE.md`, 4 public GitHub repos & push | S | 4,000 / ~3,400 | `5b29606` | `DONE` |
| **Stage 0** | `S0-P0.4-SP0.4.2` | Master, per-app, release & subtree-publish workflows + YAML tests | L | 14,000 / ~10,400 | `bffd312` | `DONE` |
| **Stage 0** | `S0-P0.5-SP0.5.1` | Live CI verification (6/6 green @ `a5cede2`), `dummy-probe` roundtrip | M | 8,000 / ~7,100 | `e30f1f6` | `DONE` |
| **Stage 1** (TokenPilot) | `S1-P1.1-SP1.1.1` | TokenPilot PRDs, technical architecture, SQLite/FTS5 schema, UI/security specs | M | 8,000 / ~6,100 | `635d838` | `DONE` |
| **Stage 1** | `S1-P1.2-SP1.2.1` | Rust workspace (`tp-core`, `tp-cli`) + pnpm (`ext`, `webview`, `mcp`) + VSIX | L | 14,000 / ~11,200 | `ffdfca9` | `DONE` |
| **Stage 1** | `S1-P1.3-SP1.3.1` | Tree-sitter AST indexer, ignore walker, SQLite/FTS5 store (`91.15%` cov) | XL | 22,000 / ~14,800 | `a578a9d` | `DONE` |
| **Stage 1** | `S1-P1.4-SP1.4.1` | Knowledge Graph (`graph.rs`) & hybrid anti-stale context pack (`retrieval.rs`) | L | 14,000 / ~12,400 | `08c66e6` | `DONE` |
| **Stage 1** | `S1-P1.5-SP1.5.1` | Persistent Memory (`memory.rs`, `100%` cov) & Svelte 5 Graph/Memory/Context UI | XL | 22,000 / ~16,200 | `5447908` | `DONE` |
| **Stage 2** (TokenPilot) | `S2-P2.1-SP2.1.1` | `tiktoken-rs`, 7-category prompt extraction, 3 compression modes & retention | XL | 22,000 / ~15,600 | `03317fc` | `DONE` |
| **Stage 2** | `S2-P2.2-SP2.2.1` | Analytics/privacy/redactor, IDE capture, PromptWorkbench & Analytics UI | XL | 22,000 / ~16,900 | `dfa319b` | `DONE` |
| **Stage 3** (TokenPilot) | `S3-P3.1-SP3.1.1` | Dev Intelligence Core (`intel.rs` `93.45%` cov): explain, impact, RCA, review, routing | XL | 22,000 / ~16,400 | `903ba24` | `DONE` |
| **Stage 3** | `S3-P3.2-SP3.2.1` | 16-tool `tp-mcp`, `IntelligencePanel.svelte`, build-order & VSIX (`44.58 KB`) | L | 14,000 / ~10,800 | `f07b063` | `DONE` |
| **Stages 4–6** (Road Rush) | `S4-P4.1-SP4.1.1` | Godot 4.3 project, 60 Hz sim core, fair traffic (`10,200` ticks), neon 2.5D UI | XL | 22,000 / ~15,200 | `42516aa` | `DONE` |
| **Stages 4–6** | `S4-P4.2-SP4.2.1` | 5 modes + Boss Escape, 4 cars + 5 upgrades, SFX/haptics, ghost replay, SHA-256 save | XL | 22,000 / ~16,100 | `6b086e7` | `DONE` |
| **Stages 7–9** (Chrono) | `S7-P7.1-SP7.1.1` | Flutter multi-platform shell + Rust `chrono-core`, calendars, DST, workdays, RRULE/ICS | XL | 22,000 / ~16,800 | `1471c1c` | `DONE` |
| **Stages 7–9** | `S7-P7.2-SP7.2.1` | `rusqlite` `store.rs`, 9 views, 8 themes, calculators, TZ planner, ICS & Web build | XL | 22,000 / ~17,400 | `9b28c80` | `DONE` |
| **Stage 10** (Audit) | `S10-P10.1-SP10.1.1` | Cross-app isolation, CI runner fixes (`c266bf4`), full test gates & standalone sync (`78cf92b`) | L | 14,000 / ~9,600 | `67adc7e` | `DONE` |

---

## 3. Component Walkthrough: What Is Implemented

### 3.1 Platform, Governance & CI Infrastructure
- **Policies & Agent Tooling:** [ENGINEERING_CONTRACT.md](../engineering/contracts/ENGINEERING_CONTRACT.md), [STANDARDS.md](../engineering/standards/STANDARDS.md), [SECURITY.md](../engineering/security/SECURITY.md), 13 subagent role definitions (`agents/`), 11 workflow skills (`.agents/skills/`), and the `.agents/plugins/appsuite-eng/` plugin (`safety_gate.py` `PreToolUse` hook).
- **Orchestrators & Registry (`platform/`):**
  - `platform/app-registry/registry.json` & `validator.py`: Configuration-driven app registry (`--detect` path filter support).
  - `platform/app-scaffolder/scaffolder.py`: Generates conforming app workspaces cleanly.
  - `platform/build-orchestrator/`, `platform/test-orchestrator/`, & `platform/repository-publisher/`: Orchestration + bare-git & live GitHub subtree publishing (`14/14` pytest passing).
- **Security & CI Workflows:**
  - `tooling/secret_scan.py`: Scans workspace files for hardcoded credentials (`findings: []`).
  - `.github/workflows/`: `ci-master.yml`, `ci-platform.yml`, `ci-tokenpilot.yml`, `ci-road-rush.yml`, `ci-chrono.yml`, `publish-standalone.yml`, `release-apps.yml`, plus `.github/actions/emit-artifact-metadata/`.

### 3.2 TokenPilot (`apps/tokenpilot/`) — Stages 1–3 (`TP-01..TP-09` Verified)
- **Rust Core (`crates/tp-core/src/` & `crates/tp-cli/`):**
  - `walker.rs`, `parser.rs`, `store.rs`: `.gitignore`-respecting scanner, multi-language Tree-sitter AST extractor (functions, structs/classes, imports, calls, requirement tags), SQLite/FTS5 index with SHA-256 invalidation.
  - `graph.rs` & `retrieval.rs`: Knowledge graph adjacency, requirement traceability, deduplicated token-budgeted context packing with anti-stale live-disk reload.
  - `memory.rs`: Versioned project memory CRUD with SHA-256 source freshness verification (`100.00%` line coverage).
  - `tokenizer.rs` & `prompt.rs`: `tiktoken-rs` BPE counting, 7-category structured requirement extraction, 3 compression modes (`conservative`/`balanced`/`aggressive`), mandatory-detail retention guard with safe fallback, and SQLite `prompt_audit`.
  - `analytics.rs`: `usage_events` and `privacy_settings` store strictly separating measured provider usage vs. estimated savings, upload gates, daily budget caps, and secret redactor (`ghp_`/`sk-`/`AKIA`/PEM masking, `94.62%` line coverage).
  - `intel.rs`: `explain_symbol`, `analyze_change_impact` (blast radius), `investigate_bug` (RCA + FTS5/verified issue memory), `review_and_drift_check` (cross-app drift, unsafe/eval sinks, >80-line refactoring checks), `select_focused_tests`, `decompose_task`, `list_prompt_templates`, and `recommend_model_route` (`93.45%` line coverage).
- **MCP Server, Extension & Svelte 5 Webview:**
  - `packages/tp-mcp/`: Stdio JSON-RPC MCP server exposing **16 tools** (`tp_health`, `tp_search`, `tp_graph`, `tp_trace`, `tp_context_pack`, `tp_memory_put`, `tp_memory_list`, `tp_optimize_prompt`, `tp_explain`, `tp_impact`, `tp_rca`, `tp_review`, `tp_select_tests`, `tp_decompose`, `tp_templates`, `tp_route_model`).
  - `packages/tp-extension/` & `packages/tp-webview/`: Status bar, tree view, editor selection & clipboard prompt capture, `WebviewMessageRouter` method allowlist, and 6-tab Svelte 5 workbench (`Graph`, `Prompt`, `Intelligence`, `Memory`, `Context`, `Analytics`), packaged cleanly into `tokenpilot.vsix` (`17 files, 44.58 KB`).
- **Verified Metrics:** `24/24` Rust tests passing (**91.41%** line coverage), `0` clippy warnings, `7/7` Vitest tests, `tsc --noEmit` & `vite build` clean, live `tokenpilot.exe` smoke tested.

### 3.3 Road Rush (`apps/road-rush/`) — Stages 4–6 (`RR-01..RR-10` Verified)
- **Decoupled 60 Hz Simulation (`src/sim/`):**
  - `game_config.gd`, `prng.gd`, `vehicle_state.gd`, `collision.gd`: Fixed `1/60s` logic loop, continuous lateral acceleration/damping & clamping, swept-AABB collision preventing boost tunneling, and near-miss halo bonus triggers.
  - `traffic_gen.gd`: **Provably fair corridor traffic generator** verified over `10,200` simulation ticks (`3` seeds × `3,400` ticks) guaranteeing passable lanes and reachable transitions on every wave.
  - `modes.gd`, `garage.gd`, `replay.gd`, `simulation.gd`: 5 modes (`endless`, `levels`, `missions` Boss Escape with lane-telegraphed plasma strikes, `time_trial` 45s sprint, `daily` ISO-date seed), 4 unlockable vehicles (`crimson_viper`, `cyan_phantom`, `emerald_apex`, `gold_valkyrie`), 5 functional upgrades (`accel`, `handling`, `boost`, `shield`, `magnet`), roadside pickups, shield absorption (`1.6s` invulnerability), and deterministic Ghost Racer playback.
- **Input, Neon 2.5D Render, Audio, Save & HUD:**
  - `input_normalizer.gd`: Unified keyboard, controller deadzone/sensitivity, swipe, touch steering zones, and steering inversion.
  - `renderer_bridge.gd` & `sfx_engine.gd`: 2.5D indigo/magenta perspective highway, light trails, Boss Juggernaut + hazard indicators, `clear`/`neon_rain`/`cyber_fog` weather, 3 graphics quality levels, 3 colorblind palettes, reduced shake/flash toggles, procedural `AudioStreamGenerator` SFX + handheld haptics.
  - `save_store.gd`: `user://` JSON save wrapped in SHA-256 tamper-rejection envelope.
- **Verified Metrics:** `7/7` GUT suites (`20/20` tests, `213` assertions passed including `<500 ms` 600-tick 60 FPS frame budget), `godot --headless --quit` scene launch clean, `gdlint` (`0` issues).

### 3.4 Chrono (`apps/chrono/`) — Stages 7–9 (`CH-01..CH-12` Verified)
- **Rust Date Engine (`rust/chrono-core/src/` & `rust/chrono-cli/`):**
  - `types.rs` & `arithmetic.rs`: Strict type-level separation of `CalendarDelta` (calendar units) vs. `ExactDuration` (SI seconds), 4/100/400 proleptic leap rules, `MonthEndPolicy` (`Clamp`/`Overflow`/`PreserveEndOfMonth`), `Feb29Policy` (`ClampFeb28`/`RollMar01`/`StrictError`), inclusive/exclusive diffs, fiscal/academic periods.
  - `calendars.rs`: Proleptic Gregorian ↔ JDN (`-9999..+9999`), ISO-8601 week numbering, Julian historical Oct 1582 reform cutover, Tabular Islamic (Hijri), Hebrew (Molad Tishri + Dechiyot), and Lunar synodic phase approximation (`is_approximate: true`).
  - `tz.rs`, `workdays.rs`, `patterns.rs`: IANA TZDB (`chrono-tz`) DST spring-forward gap & fall-back fold resolution, custom weekend sets (`Sat–Sun`, `Fri–Sat`), fixed/observed/nth-weekday/exact holidays, Friday-13th finder, matching calendar years, weekday distribution, verified milestones.
  - `rrule.rs`, `ics.rs`, `store.rs`, `lib.rs`: RFC 5545 `RRULE`/`EXDATE`/`RDATE`, `VCALENDAR`/`VEVENT` parse/serialize roundtrip, `rusqlite` SQLite storage (`store.rs` `91.30%` cov), JSON command dispatcher, and C-ABI FFI (`chrono_dispatch_json`/`chrono_free_string`).
- **Flutter Multi-Platform App (`lib/`):**
  - `date_math.dart`, `chrono_ffi*.dart`, `chrono_repository.dart`: Pure-Dart parity engine across all 6 Flutter platforms + conditional `dart:ffi` native bridge + event/task/milestone search & ICS/JSON/CSV import/export.
  - `chrono_themes.dart`: All **8 WCAG-AA themes** (`Aurora`, `Glass`, `Neon`, `Minimal`, `Nature`, `Pastel`, `Dark Pro`, `Classic`) + typography scaling.
  - `calendar_views.dart`, `intelligence_views.dart`, `planner_and_studio.dart`, `main.dart`: All **9 calendar views** (`day`, `week`, `workweek`, `month`, `quarter`, `year`, `multiYear`, `agenda`, `timeline`), `-9999..+9999` year jump, calculator & error states, World TZ planner slider, and Theme/ICS Studio.
- **Verified Metrics:** `7/7` Rust tests (**90.88%** line coverage), `0` clippy warnings, `flutter analyze` clean, `3/3` Flutter tests (**91.13%** Dart LCOV coverage), and `flutter build web --release` passed.

---

## 4. Comprehensive Gap Analysis (Verified Findings)

### P0 — Critical Security & Supply-Chain Gaps
1. **Vulnerable `libsqlite3-sys v0.30.1` (`RUSTSEC-2026-0459`) in TokenPilot & Chrono:**
   - **Observed:** Running `cargo audit` fails (`exit=1`) on both [apps/tokenpilot/crates/Cargo.lock](../apps/tokenpilot/crates/Cargo.lock) and [apps/chrono/rust/Cargo.lock](../apps/chrono/rust/Cargo.lock) due to `rusqlite v0.32.1` pulling in `libsqlite3-sys v0.30.1` (**CVE-2026-119375**, CVSS `6.8` medium, `>=0.39.0` required).
   - **Action:** Upgrade `rusqlite` in both Cargo workspaces (`>= 0.39` compatible release), regenerate `Cargo.lock`, and re-run tests + `cargo audit`.
2. **Unmaintained Crate Advisories in Chrono:**
   - **Observed:** `cargo audit` warns on `chrono v0.4.45` (`RUSTSEC-2026-0543`) and `chrono-tz v0.10.4` (`RUSTSEC-2026-0555`, marked unmaintained `2026-09-14`).
   - **Action:** Plan migration to a maintained Rust datetime/IANA-TZ stack (e.g., `jiff`).
3. **CI Workflows Do Not Enforce `cargo audit` or `>= 90%` Coverage:**
   - **Observed:** Even though `platform/app-registry/registry.json` lists `cargo audit`, neither `ci-tokenpilot.yml` nor `ci-chrono.yml` executes `cargo audit` or enforces `cargo llvm-cov >= 90%` in GitHub Actions yet.

### P1 — Runtime Wiring & CI Verification Gaps
4. **Chrono `dart:ffi` Marshal Returns `null` at Runtime:**
   - **Observed:** [chrono_ffi_native.dart](../apps/chrono/lib/core/chrono_ffi_native.dart#L42-L48) binds native C-ABI symbols (`chrono_dispatch_json`, `chrono_free_string`), but `evalJsonIfAvailable` returns `null`, falling back to `ChronoMath` in Dart. Compiled `chrono_core` shared libraries are also not bundled into Flutter build scripts yet.
   - **Action:** Add UTF-8 pointer marshaling via `package:ffi`, copy `chrono_core.dll`/`.so`/`.dylib` during Flutter native builds, and use Rust FFI as the primary runtime evaluator on desktop/mobile.
5. **Chrono Flutter UI Persistence Is In-Memory (`List<ChronoEntry>`):**
   - **Observed:** `ChronoRepository` in [chrono_repository.dart](../apps/chrono/lib/data/chrono_repository.dart) keeps UI entries in memory (lost on process exit unless exported via ICS/JSON) rather than invoking Rust's SQLite `ChronoStore` (`store.rs`) or Flutter SQLite/Preferences storage, and expands only weekly `RRULE` modulo 7 in Dart rather than delegating `rrule.rs`.
6. **Chrono Native OS Plugins Absent (`pubspec.yaml`):**
   - OS local notification scheduling, live CalDAV HTTP synchronization, and desktop/mobile home-screen widgets require platform plugins (`flutter_local_notifications`, HTTP CalDAV client, widget extensions) beyond the baseline `flutter` SDK dependencies currently in `pubspec.yaml`.
7. **TokenPilot Live Workspace Watchers, Vector Search & HTTP LLM Proxy:**
   - [extension.ts](../apps/tokenpilot/packages/tp-extension/src/extension.ts) uses manual/command triggers rather than a `FileSystemWatcher` auto-indexing on save or automated Git hook installation.
   - `tp-core` implements AST + FTS5 + graph retrieval without a local dense vector index ("optional local semantic search"), and `recommend_model_route` emits routing commands without proxying live Ollama/provider HTTP requests.
8. **Remote CI Matrix Proof Pending Post-`c266bf4`:**
   - Prior GitHub Actions runs failed on Road Rush setup (`6b086e7`, `4.3` vs `4.3.0`) and Chrono `linux`/`android` builds (`9b28c80`). Fixes committed in `c266bf4` (`ci-road-rush.yml`, `ci-chrono.yml`) only edited `.github/workflows/`, so path-filtered per-app workflows did not auto-trigger yet.
   - Standalone repos pushed via subtree split (`dayashimoga/{road-rush,chrono,tokenpilot}`) do not contain `.github/workflows/` of their own, and automated CI mirror pushing requires setting `STANDALONE_PUBLISH_TOKEN` plus store signing keys in GitHub Secrets.

### P2 — Depth, Testing & Hygiene Refinements
9. **Per-Crate Coverage & UI E2E Splits:**
   - TokenPilot's Rust workspace averages `91.41%`, while CLI/RPC glue files `tp-core/src/lib.rs` (`87.20%`) and `tp-cli/src/main.rs` (`85.56%`) sit under `90%`; TokenPilot Svelte UI lacks Playwright browser tests.
   - Chrono Dart averages `91.13%` widget/unit coverage without golden pixel screenshot regression tests.
   - Road Rush headless GUT tests (`20/20`) verify simulation/input/collision thoroughly, without live GPU frame screenshot tests, GPU bloom shaders, multi-sector `levels`, or dedicated `Dual Control`/`Slalom` sub-modes in `modes.gd`.
10. **Status Ledger Minor Commit Field Lag:**
    - Row `S10-P10.1-SP10.1.1` in [PROJECT_STATUS.md](PROJECT_STATUS.md#L44) still displays `Pending commit` even though commits `67adc7e`, `c266bf4`, and `78cf92b` are already pushed to `origin/main`.

---

## 5. Recommended Next Action Roadmap

1. **Immediate Security Patch:** Upgrade `rusqlite` (`libsqlite3-sys >= 0.39.0`) in both `apps/tokenpilot/crates` and `apps/chrono/rust`, add `cargo audit` into `ci-tokenpilot.yml` & `ci-chrono.yml`, and sync `PROJECT_STATUS.md` row `S10-P10.1-SP10.1.1`.
2. **Remote CI Confirmation:** Manually run `workflow_dispatch` on **Road Rush CI & Release** and **Chrono CI & Release** (`platforms: all`) to verify Linux GTK, Java 17 Android APK/AAB, and Godot `4.3.0` exports turn 100% green on GitHub Actions.
3. **Runtime Integration Hardening:** Complete Chrono's UTF-8 FFI bridge (`chrono_ffi_native.dart` → `store.rs` + `rrule.rs`) and add a debounced `FileSystemWatcher` incremental re-index in TokenPilot (`extension.ts`).
4. **Post-v1.0 Depth:** Migrate `chrono`/`chrono-tz` to `jiff`, expand Road Rush sub-modes & shaders behind `RendererBridge`, add Playwright UI tests for TokenPilot Svelte Webview, and add optional notification/CalDAV adapters for Chrono.
