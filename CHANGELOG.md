# Changelog

Append-only history for `universal-apps`. Never rewrite or delete historical entries.

## [Unreleased]

### 2026-12-04 — Stage 0 / Phase 0.1 / Subphase 0.1.1
- Initialized canonical git repository `universal-apps` on `main` at `H:\appsuite`.
- Created monorepo directory skeleton (`apps/`, `engineering/`, `platform/`, `tooling/`, `agents/`, `.agents/`, `.github/`, `docs/`).
- Added `.gitignore`, `.gitattributes`, `README.md`, `TODO.md`, `CHANGELOG.md`.
- Authored baseline `docs/PRODUCT_REQUIREMENTS.md`, `docs/TECHNICAL_ARCHITECTURE.md`, `docs/PLATFORM_COMPATIBILITY.md`, `docs/PROJECT_STATUS.md`, `docs/adr/ADR-0001-monorepo-and-subtree-publishing.md`, and `docs/adr/ADR-0002-tech-stack-selection.md`.

### 2026-12-04 — Stage 0 / Phase 0.1 / Subphase 0.1.2
- Authored [`engineering/contracts/ENGINEERING_CONTRACT.md`](engineering/contracts/ENGINEERING_CONTRACT.md) (Global Engineering Contract, DoR, DoD).
- Authored [`engineering/standards/STANDARDS.md`](engineering/standards/STANDARDS.md), [`engineering/standards/TOKEN_EFFICIENCY_GUIDE.md`](engineering/standards/TOKEN_EFFICIENCY_GUIDE.md), [`engineering/security/SECURITY.md`](engineering/security/SECURITY.md), and [`engineering/release/RELEASE_POLICY.md`](engineering/release/RELEASE_POLICY.md).
- Authored [`docs/TEST_STRATEGY.md`](docs/TEST_STRATEGY.md), [`docs/REQUIREMENT_TRACEABILITY.md`](docs/REQUIREMENT_TRACEABILITY.md), [`docs/DEVELOPMENT_GUIDE.md`](docs/DEVELOPMENT_GUIDE.md), [`docs/CODEBASE_GUIDE.md`](docs/CODEBASE_GUIDE.md), and [`docs/USER_GUIDE.md`](docs/USER_GUIDE.md).
- Initialized append-only [`tooling/token_ledger.jsonl`](tooling/token_ledger.jsonl) and updated `TODO.md` and `docs/PROJECT_STATUS.md`.

### 2026-12-04 — Stage 0 / Phase 0.2 / Subphase 0.2.1
- Authored root [`AGENTS.md`](AGENTS.md) and [`docs/AGENT_GUIDE.md`](docs/AGENT_GUIDE.md).
- Added 13 specialized subagent role specs in [`agents/ROSTER.md`](agents/ROSTER.md) and [`agents/roster.json`](agents/roster.json).
- Created 11 Antigravity skills in `.agents/skills/*/SKILL.md` (requirements, architecture, implementation, UI/UX, QA, security, performance, docs, CI, release, token efficiency).
- Updated `TODO.md`, `docs/PROJECT_STATUS.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 0 / Phase 0.2 / Subphase 0.2.2
- Configured Antigravity plugin [`.agents/plugins/appsuite-eng/`](.agents/plugins/appsuite-eng/plugin.json) with `hooks.json`, `rules/AGENTS.md`, `scripts/safety_gate.py`, and `scripts/test_safety_gate.py`.
- Added [`.agents/skills.json`](.agents/skills.json) and updated [`docs/AGENT_GUIDE.md`](docs/AGENT_GUIDE.md), `TODO.md`, `docs/PROJECT_STATUS.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 0 / Phase 0.3 / Subphase 0.3.1
- Implemented [`platform/app-registry/registry.json`](platform/app-registry/registry.json), [`registry.schema.json`](platform/app-registry/registry.schema.json), and [`validator.py`](platform/app-registry/validator.py).
- Implemented [`platform/app-scaffolder/scaffolder.py`](platform/app-scaffolder/scaffolder.py) and [`platform/pyproject.toml`](platform/pyproject.toml) with unit/integration tests (`platform/tests/test_registry_and_scaffolder.py`, 6/6 passed, 93% coverage).
- Fixed `PreToolUse` hook response in [`.agents/plugins/appsuite-eng/scripts/safety_gate.py`](.agents/plugins/appsuite-eng/scripts/safety_gate.py) to always emit required `decision` (`allow`/`ask`/`deny`) + updated `test_safety_gate.py` (5/5 passed).
- Synced `registry.json` references and updated `TODO.md`, `docs/REQUIREMENT_TRACEABILITY.md`, `docs/PROJECT_STATUS.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 0 / Phase 0.3 / Subphase 0.3.2
- Implemented [`platform/build-orchestrator/build_orchestrator.py`](platform/build-orchestrator/build_orchestrator.py), [`platform/test-orchestrator/test_orchestrator.py`](platform/test-orchestrator/test_orchestrator.py), [`platform/repository-publisher/publisher.py`](platform/repository-publisher/publisher.py), and [`tooling/secret_scan.py`](tooling/secret_scan.py).
- Added unit and real bare-git subtree integration tests in [`platform/tests/test_orchestrators_and_publisher.py`](platform/tests/test_orchestrators_and_publisher.py).
- Updated `TODO.md`, `docs/REQUIREMENT_TRACEABILITY.md`, `docs/PROJECT_STATUS.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 0 / Phase 0.4 / Subphase 0.4.1
- Added GitHub issue templates (`bug_report.yml`, `feature_request.yml`, `config.yml`), [`pull_request_template.md`](.github/pull_request_template.md), and [`docs/BUILD_AND_RELEASE.md`](docs/BUILD_AND_RELEASE.md).
- Created public GitHub repositories under `dayashimoga`: `universal-apps`, `road-rush`, `chrono`, and `tokenpilot`.
- Configured `origin` remote and pushed `main` to `universal-apps`; updated `TODO.md`, `docs/PROJECT_STATUS.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 0 / Phase 0.4 / Subphase 0.4.2
- Added reusable composite metadata action [`.github/actions/emit-artifact-metadata/action.yml`](.github/actions/emit-artifact-metadata/action.yml) and `--detect` CLI flag to [`platform/app-registry/validator.py`](platform/app-registry/validator.py).
- Added GitHub Actions workflows: `ci-master.yml`, `ci-platform.yml`, `ci-road-rush.yml`, `ci-chrono.yml`, `ci-tokenpilot.yml`, and `publish-standalone.yml`.
- Added workflow YAML/permission/dispatch validation tests in [`platform/tests/test_workflows.py`](platform/tests/test_workflows.py) and locked `pyyaml` in `platform/uv.lock`.
- Updated `TODO.md`, `docs/REQUIREMENT_TRACEABILITY.md`, `docs/PROJECT_STATUS.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 0 / Phase 0.5 / Subphase 0.5.1 (Stage 0 Complete)
- Diagnosed and fixed initial GitHub Actions failures (`apps/*/VERSION` tracked for CI checkout + extracted `release-apps.yml` so reusable `ci-*.yml` workflows stay `contents: read`).
- Verified all 6 live GitHub Actions workflows green at `a5cede2` (`ci-platform`, `ci-master`, `ci-road-rush`, `ci-chrono`, `ci-tokenpilot`, `publish-standalone`).
- Executed live `dummy-probe` future-app scaffold/registry/CI-detect/build-plan/removal roundtrip and `repository-publisher` dry-run against `dayashimoga/*`.
- Marked `PLT-01`, `PLT-03`, `PLT-04` `VERIFIED` in `docs/REQUIREMENT_TRACEABILITY.md`, completed Stage 0 in `docs/PROJECT_STATUS.md`, and logged `S0-P0.5-SP0.5.1` in `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 1 / Phase 1.1 / Subphase 1.1.1
- Authored standalone TokenPilot documentation under `apps/tokenpilot/`: `README.md`, `CHANGELOG.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/TECHNICAL_ARCHITECTURE.md`, `docs/SECURITY.md`, and `docs/UI_SPEC.md`.
- Updated `docs/REQUIREMENT_TRACEABILITY.md` (`TP-01..09` -> `IN_PROGRESS`), `TODO.md`, `docs/PROJECT_STATUS.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 1 / Phase 1.2 / Subphase 1.2.1
- Implemented TokenPilot Rust workspace (`crates/tp-core`, `crates/tp-cli`) and `pnpm` workspace (`packages/tp-extension`, `packages/tp-webview`, `packages/tp-mcp`) with live stdio JSON-RPC bridge, `.vsix` packaging, and locked `Cargo.lock` + `pnpm-lock.yaml`.
- Updated `.github/workflows/ci-tokenpilot.yml` (`cargo build --bin tokenpilot` + `pnpm 12.23.0`), `TODO.md`, `docs/PROJECT_STATUS.md`, `docs/REQUIREMENT_TRACEABILITY.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 1 / Phase 1.3 / Subphase 1.3.1
- Implemented TokenPilot's `.gitignore`/generated-file walker (`walker.rs`), Tree-sitter AST + multi-language parser (`parser.rs`), and SQLite/FTS5 incremental store + stale memory invalidation (`store.rs`).
- Added CLI subcommands (`index`, `status`, `search`) and JSON-RPC endpoints (`index.run`, `index.status`, `symbols.search`), achieving 11/11 Rust tests (`91.15%` line coverage via `cargo llvm-cov`) and 0 clippy warnings.
- Updated `.gitignore`, `TODO.md`, `docs/PROJECT_STATUS.md`, `docs/REQUIREMENT_TRACEABILITY.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 1 / Phase 1.4 / Subphase 1.4.1
- Implemented Knowledge Graph traversal & requirement traceability (`crates/tp-core/src/graph.rs`) and hybrid context pack optimization with anti-stale live-disk reload (`crates/tp-core/src/retrieval.rs`).
- Wired `graph`, `trace`, `context` into `tp-cli`, JSON-RPC handlers, and `tp-mcp` (`tp_search`, `tp_graph`, `tp_trace`, `tp_context_pack`), achieving 14/14 Rust tests (`91.01%` line coverage via `cargo llvm-cov`) and 3/3 Vitest tests.
- Updated `TODO.md`, `docs/PROJECT_STATUS.md`, `docs/REQUIREMENT_TRACEABILITY.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 1 / Phase 1.5 / Subphase 1.5.1 (Stage 1 Complete)
- Implemented Persistent Project Memory (`crates/tp-core/src/memory.rs`) with live SHA-256 staleness verification, wired into RPC, `tp-mcp`, and `WebviewMessageRouter` (`webviewHost.ts`).
- Built TokenPilot's GitNexus-inspired Svelte 5 interactive Knowledge Graph Explorer, Memory Inspector, and Context Pack Preview (`App.svelte`, `graphLayout.ts`, `bridge.ts`), bundled into `tokenpilot.vsix` (`37.4 KB`).
- Verified 15/15 Rust tests (`91.32%` line coverage via `cargo llvm-cov`), 7/7 Vitest tests, TypeScript lint, and `TP-04`/`TP-05` marked `VERIFIED`.

### 2026-12-04 — Stage 2 / Phase 2.1 / Subphase 2.1.1
- Implemented TokenPilot `tiktoken-rs` tokenizer engine (`tokenizer.rs`), structured prompt extractor, 3 compression modes with retention verification & safe fallback, and SQLite `prompt_audit` history (`prompt.rs`).
- Wired `optimize` & `prompt-audit` into `tp-cli`, `prompt.*` RPC methods, `webviewHost.ts`, and `tp_optimize_prompt` in `tp-mcp`, achieving 19/19 Rust tests (`90.85%` line coverage via `cargo llvm-cov`) and `0` clippy warnings.
- Updated `TODO.md`, `docs/PROJECT_STATUS.md`, `docs/REQUIREMENT_TRACEABILITY.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 2 / Phase 2.2 / Subphase 2.2.1 (Stage 2 Complete)
- Implemented `crates/tp-core/src/analytics.rs` (`usage_events`, `privacy_settings`, measured-vs-estimated accounting, budget cap enforcement, upload gate, and secret redactor) + `analytics` & `redact` CLI commands.
- Added documented VS Code/Antigravity capture commands (`tokenpilot.captureSelection`, `tokenpilot.captureClipboard`) and Svelte 5 `PromptWorkbench.svelte` & `AnalyticsPanel.svelte`, packaged in `tokenpilot.vsix` (`42.23 KB`).
- Verified 21/21 Rust tests (`90.65%` line coverage via `cargo llvm-cov`), 7/7 Vitest tests, TypeScript lint, and marked `TP-02`, `TP-03`, `TP-08`, `TP-09` `VERIFIED`.

### 2026-12-04 — Stage 3 / Phase 3.1 / Subphase 3.1.1
- Implemented TokenPilot Development Intelligence Core (`apps/tokenpilot/crates/tp-core/src/intel.rs`): symbol explanation, transitive blast-radius analysis, root-cause bug investigation + verified issue memory matching with FTS5 fallback, refactoring/security/architecture-drift review, focused test selection, task decomposition, prompt templates, and privacy-aware model/local-LLM routing.
- Wired `intel.explain`, `intel.impact`, `intel.rca`, `intel.review`, `intel.select_tests`, `intel.decompose`, `intel.templates`, and `intel.route` into JSON-RPC (`lib.rs`), webview host allowlist (`webviewHost.ts`), and `tp-cli` (`explain`, `impact`, `review`, `select-tests`).
- Verified 24/24 Rust tests (`91.41%` line coverage overall via `cargo llvm-cov`, `93.45%` on `intel.rs`), `0` clippy warnings, 7/7 Vitest tests, TypeScript lint, and `pnpm build`.
- Updated `TODO.md`, `docs/PROJECT_STATUS.md`, `docs/REQUIREMENT_TRACEABILITY.md`, and `tooling/token_ledger.jsonl`.

### 2026-12-04 — Stage 3 / Phase 3.2 / Subphase 3.2.1 (TokenPilot Stage 3 Complete)
- Exposed all 8 Development Intelligence tools in `packages/tp-mcp/src/server.ts` (16 total MCP tools) + unit tests in `server.test.ts` and `webviewHost.test.ts`.
- Built Svelte 5 `IntelligencePanel.svelte` and integrated the `intelligence` tab + template handoff into `App.svelte`.
- Fixed `tp-webview`-first build ordering in `apps/tokenpilot/package.json` and `-o tokenpilot.vsix` packaging (`17 files, 44.58 KB`), synced standalone TokenPilot docs (`README.md`, `TECHNICAL_ARCHITECTURE.md`, `UI_SPEC.md`), and verified `secret_scan.py`, `validator.py --detect`, markdown standalone link check (`44` files, `0` broken, `0` escaping `apps/tokenpilot`), `7/7` Vitest tests, `tsc --noEmit`, and `TP-01`/`TP-07` marked `VERIFIED`.

### 2026-12-04 — Stage 4 / Phase 4.1 / Subphase 4.1.1 (Road Rush Foundation)
- Authored standalone Road Rush documentation (`README.md`, `CHANGELOG.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/TECHNICAL_ARCHITECTURE.md`, `docs/UI_SPEC.md`, `docs/SECURITY.md`).
- Initialized Godot 4.3 project (`apps/road-rush/project.godot`, `export_presets.cfg`, `.gitignore`) and headless GUT test harness (`addons/gut/test.gd`, `gut_cmdln.gd`).
- Implemented decoupled 60 Hz deterministic simulation core (`src/sim/game_config.gd`, `prng.gd`, `vehicle_state.gd`, `collision.gd`, `traffic_gen.gd`, `simulation.gd`) featuring swept-AABB collision, near-miss halo detection, and provably fair open-corridor traffic invariants.
- Implemented multi-input normalizer (`src/input/input_normalizer.gd`), neon 2.5D `RendererBridge` (`src/render/renderer_bridge.gd`), HUD controller with reduced-shake toggle (`src/ui/hud_controller.gd`), and playable `scenes/Main.tscn` (`src/main.gd`).
- Verified `gdlint src/ tests/` (`0` issues), `godot --headless --path apps/road-rush -s addons/gut/gut_cmdln.gd -gexit` (`4/4` suites, `11/11` tests, `177` assertions, including `10,200`-tick corridor solvability), `--quit` scene smoke launch, and updated `.github/workflows/ci-road-rush.yml` (`--import` + `set -o pipefail`).

### 2026-12-04 — Stage 4 / Phase 4.2 / Subphase 4.2.1 (Road Rush Complete)
- Added 5 game modes (`endless`, `levels`, `missions` Boss Escape, `time_trial`, `daily` deterministic date seed) in `apps/road-rush/src/sim/modes.gd`.
- Implemented functional Vehicle Garage & stat upgrades (`src/sim/garage.gd`: 4 unlockable neon cars, 5 stat upgrades backed by real acceleration/handling/boost/shield/pickup-magnet physics).
- Added deterministic replay & Ghost Racer (`src/sim/replay.gd`), SHA-256 envelope persistence (`src/persistence/save_store.gd`), synthesized audio/haptics bridge (`src/audio/sfx_engine.gd`), dynamic weather (`clear`, `neon_rain`, `cyber_fog`), graphics presets, and accessibility toggles (`renderer_bridge.gd`, `hud_controller.gd`, `main.gd`).
- Added 3 GUT suites + 60 FPS frame budget test (`20/20` tests across `7` suites), verified `gdlint` clean, `secret_scan.py` clean, and marked `RR-05..RR-10` `VERIFIED`.

### 2026-12-04 — Stage 7 / Phase 7.1 / Subphase 7.1.1 (Chrono Date Engine Foundation)
- Initialized multi-platform Flutter app shell (`apps/chrono/` targeting `windows`, `linux`, `macos`, `web`, `android`, `ios`), standalone docs (`README.md`, `CHANGELOG.md`, `docs/*.md`), and Rust workspace (`apps/chrono/rust/chrono-core`, `chrono-cli`).
- Implemented strict `CalendarDelta` vs `ExactDuration` arithmetic (`arithmetic.rs`), Proleptic Gregorian/ISO-8601/Julian 1582 reform/Tabular Hijri/Hebrew/Lunar conversions (`calendars.rs`), IANA `chrono-tz` DST gap/fold resolution (`tz.rs`), customizable workdays & holiday rules (`workdays.rs`), Friday-13th/matching-year/weekday distribution patterns (`patterns.rs`), RFC 5545 `RRULE`/`EXDATE`/`RDATE` (`rrule.rs`) & `ICS` parser/serializer (`ics.rs`), and C-ABI FFI + CLI dispatcher (`lib.rs`, `chrono-cli`).
- Verified `6/6` Rust tests (`reference_vectors.rs` + `cli_tests.rs`) at **91.30%** line coverage via `cargo llvm-cov`, `0` clippy warnings, `flutter analyze` clean, `flutter test` (`1/1`), `secret_scan.py` clean, and updated `REQUIREMENT_TRACEABILITY.md` (`CH-04`, `CH-06`, `CH-08`, `CH-12` → `VERIFIED`).

### 2026-12-04 — Stage 7 / Phase 7.2 / Subphase 7.2.1 (Chrono Stages 7–9 Complete)
- Added `rusqlite` SQLite storage (`rust/chrono-core/src/store.rs`) + `store_*` dispatcher ops, pure-Dart parity engine (`lib/core/date_math.dart`), conditional `dart:ffi` bridge (`lib/core/chrono_ffi*.dart`), repository (`lib/data/chrono_repository.dart`), and 8 WCAG-AA themes (`lib/theme/chrono_themes.dart`).
- Built complete Flutter UI across 9 calendar views, unlimited year navigation & comparisons, strict `CalendarDelta`/Month-End/Feb-29/pattern calculators, multi-TZ planner, ICS/JSON/CSV export/import & Theme Studio.
- Verified `7/7` Rust tests (**90.88%** llvm-cov), `0` clippy warnings, `flutter analyze` clean, `3/3` Flutter tests (**91.13%** Dart LCOV), `flutter build web --release`, `secret_scan.py`, and marked `CH-01..CH-12` all `VERIFIED`.

### 2026-12-04 — Stage 10 / Phase 10.1 / Subphase 10.1.1 (Ecosystem Audit Complete)
- Fixed `GODOT_VERSION` to `"4.3.0"` in `.github/workflows/ci-road-rush.yml` after inspecting live GitHub Actions `chickensoft-games/setup-godot@v2` failure (`6b086e7`).
- Executed full ecosystem isolation audit across `apps/road-rush`, `apps/chrono`, and `apps/tokenpilot` (`0` cross-app imports, `0` broken/escaping markdown links across `57` `.md` files), `publisher.py --owner dayashimoga` dry-run across all 3 apps, and `secret_scan.py --path .`.
- Verified all test, lint, coverage, and build gates across TokenPilot, Road Rush, Chrono, and `platform/` after final edits, marking `UX-01`, `UX-02`, `PLT-02` `VERIFIED`.
- Executed live standalone repository subtree push (`publisher.py --owner dayashimoga --execute`) to `dayashimoga/road-rush` (`73f00c7`), `dayashimoga/chrono` (`0c33646`), and `dayashimoga/tokenpilot` (`7fd24f1`), and verified second-pass idempotency (`skipped-unchanged` across all 3).

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.1
- Authored [`docs/V2_PRODUCTION_UPGRADE_PLAN.md`](docs/V2_PRODUCTION_UPGRADE_PLAN.md) and [`docs/adr/ADR-0003-chrono-tz-modernization.md`](docs/adr/ADR-0003-chrono-tz-modernization.md).
- Upgraded `rusqlite` from `0.32` to `0.43` (`libsqlite3-sys v0.40.0`) in both TokenPilot (`apps/tokenpilot/crates`) and Chrono (`apps/chrono/rust`), eliminating CVE-2026-119375 / `RUSTSEC-2026-0459`.
- Migrated `apps/chrono/rust/chrono-core/src/tz.rs` from unmaintained `chrono` + `chrono-tz` to `jiff v1.1.0` (`tzdb-bundle-always`), eliminating `RUSTSEC-2026-0543` and `RUSTSEC-2026-0555`.
- Verified `cargo audit` exits `0` (`0` vulnerabilities, `0` warnings across 81 TokenPilot and 40 Chrono dependencies), `clippy` clean, TokenPilot `24/24` Rust tests (**91.41%** `llvm-cov`), Chrono `7/7` Rust tests (**90.18%** `llvm-cov`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.2
- Enforced automated CI security and coverage gates in `.github/workflows/ci-tokenpilot.yml` (`cargo audit`, `cargo llvm-cov >= 90%`, `pnpm audit --prod`), `.github/workflows/ci-chrono.yml` (`cargo audit`, `cargo llvm-cov >= 90%`, Dart LCOV `>= 90%`), and `.github/workflows/ci-road-rush.yml` (`gdlint`, JDK 17 + `editor_settings-4.3.tres` Android SDK/keystore, ASTC compression in `apps/road-rush/project.godot`, unsigned iOS `--export-pack` fallback).
- Added workflow self-trigger paths so per-app CI workflow edits automatically validate on push/PR.
- Lifted `apps/chrono/rust/chrono-core` coverage headroom to **92.37%** (`reference_vectors.rs`: DST `ShiftBackward`/`StrictError`, moon-phase cycle, filtered `RRULE` & `lib.rs` edge cases).
- Verified live multi-platform GitHub Actions green runs: `TokenPilot CI & Release` (`1bbc6b2`), `Road Rush CI & Release` across `linux`/`windows`/`macos`/`android`/`ios` (`551442b`), `Chrono CI & Release` across `web`/`linux`/`windows`/`macos`/`android`/`ios` (`777f0ff`), `CI Platform & Governance` (`777f0ff`), and `Publish Standalone Repositories` (`777f0ff`).

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.3 (Stage 11 Complete)
- Added self-contained standalone CI workflows (`apps/tokenpilot/.github/workflows/ci.yml`, `apps/road-rush/.github/workflows/ci.yml`, `apps/chrono/.github/workflows/ci.yml`) so standalone subtree repositories run security audits, lint, >90% coverage checks, and build verification out-of-the-box without monorepo dependencies.
- Extended `platform/app-scaffolder/scaffolder.py` to generate `.github/workflows/ci.yml` on `scaffold_app`, and added `test_standalone_app_workflows_valid_yaml_and_self_contained` to `platform/tests/test_workflows.py` (`15/15` pytest passed, `91%` coverage).
- Synced `docs/PROJECT_STATUS.md` commit SHAs, `docs/V2_PRODUCTION_UPGRADE_PLAN.md`, `TODO.md`, per-app `CHANGELOG.md`, and `tooling/token_ledger.jsonl`, completing **Stage 11**.

### 2026-12-05 — Stage 12 / Phase 12.1 / Subphase 12.1.1
- Implemented local HTTP + WebSocket JSON-RPC daemon (`tokenpilot serve` in `apps/tokenpilot/crates/tp-cli/src/server.rs` using `axum 0.8` + `tokio 1`), serving `GET /api/health`, `POST /rpc`, WebSocket `GET /rpc`, and path-traversal-guarded Svelte Webview static assets (`resolve_static_dir` + `--static-dir`), with automatic startup indexing and strict `local_only` loopback enforcement.
- Upgraded `apps/tokenpilot/packages/tp-webview/src/lib/bridge.ts` and `App.svelte` with dual-transport auto-connect (`vscode` postMessage vs. live `ws://`/`http://` `/rpc`), global `box-sizing: border-box`, and live auto-indexing on initial browser load.
- Verified `26/26` Rust tests (**91.15%** `cargo llvm-cov`), `0` clippy warnings, `cargo audit` clean (`0` vulns/`0` warnings across `135` deps), `7/7` Vitest tests (`graphLayout.test.ts` updated for HTTP RPC transport), `tsc --noEmit` clean, `pnpm audit --prod` clean, `tokenpilot.vsix` (`45.72 KB`), and live `tokenpilot.exe serve` serving `393` nodes / `3,642` edges on `127.0.0.1:4173`.

### 2026-12-05 — Stage 12 / Phase 12.1 / Subphase 12.1.2
- Implemented idempotent Git hook management in `apps/tokenpilot/crates/tp-cli/src/hooks.rs` (`tokenpilot hooks install | status | uninstall`), managing delimited `# >>> tokenpilot-hook >>>` blocks in `.git/hooks/{post-commit,post-checkout}` while preserving existing user hooks and resolving `.git` worktree gitdir files.
- Implemented debounced `vscode.workspace.createFileSystemWatcher` + `onDidSaveTextDocument` auto-indexing (`apps/tokenpilot/packages/tp-extension/src/watchCoordinator.ts` & `extension.ts`) with ignore filters (`.git`, `.tokenpilot`, `node_modules`, `target`, `dist`), non-overlapping sequential queueing, configuration properties (`tokenpilot.indexing.autoWatch`, `tokenpilot.indexing.debounceMs`), and live `indexUpdated` notification into `App.svelte`.
- Verified `28/28` Rust tests (**91.27%** `cargo llvm-cov`, `92.77%` on `hooks.rs`), `0` clippy warnings, `9/9` Vitest tests (`watchCoordinator.test.ts`), `tsc --noEmit` clean, `pnpm audit --prod` clean, `tokenpilot.vsix` (`48.94 KB`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 12 / Phase 12.1 / Subphase 12.1.3 (Phase 12.1 Complete)
- Implemented deterministic local semantic indexing in `apps/tokenpilot/crates/tp-core/src/semantic.rs` (identifier camelCase/snake_case splitting + char-3gram sparse TF-IDF vectors stored in SQLite `semantic_vectors` & `semantic_idf` tables inside `store.rs`) and `semantic.search` JSON-RPC endpoint (`lib.rs`, `webviewHost.ts`).
- Upgraded hybrid retrieval in `retrieval.rs` to fuse Exact AST match + FTS5 BM25 + TF-IDF Cosine Similarity + Dependency Graph edge-degree centrality + 1-hop neighbors, exposing `raw_workspace_tokens_estimate`, `reduction_vs_raw_pct`, and `semantic_matches_count` in `ContextPack` and `App.svelte`.
- Added automated multi-file retrieval & token-reduction benchmark (`local_semantic_retrieval_and_token_reduction_benchmark` verifying `>=45%` token reduction vs. raw repo dump with `100%` definition/caller/test recall).
- Verified `29/29` Rust tests (**91.55%** `cargo llvm-cov`: `semantic.rs` `96.73%`, `retrieval.rs` `93.81%`, `store.rs` `94.21%`), `0` clippy warnings, `cargo audit` clean (`135` deps), `9/9` Vitest tests, `tsc --noEmit` clean, `pnpm audit --prod` clean, `tokenpilot.vsix` (`49.06 KB`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 12 / Phase 12.1 / Subphase 12.1.2
- Implemented idempotent Git hook management in `apps/tokenpilot/crates/tp-cli/src/hooks.rs` (`tokenpilot hooks install | status | uninstall`), managing delimited `# >>> tokenpilot-hook >>>` blocks in `.git/hooks/{post-commit,post-checkout}` while preserving existing user hooks and resolving `.git` worktree gitdir files.
- Implemented debounced `vscode.workspace.createFileSystemWatcher` + `onDidSaveTextDocument` auto-indexing (`apps/tokenpilot/packages/tp-extension/src/watchCoordinator.ts` & `extension.ts`) with ignore filters (`.git`, `.tokenpilot`, `node_modules`, `target`, `dist`), non-overlapping sequential queueing, configuration properties (`tokenpilot.indexing.autoWatch`, `tokenpilot.indexing.debounceMs`), and live `indexUpdated` notification into `App.svelte`.
- Verified `28/28` Rust tests (**91.27%** `cargo llvm-cov`, `92.77%` on `hooks.rs`), `0` clippy warnings, `9/9` Vitest tests (`watchCoordinator.test.ts`), `tsc --noEmit` clean, `pnpm audit --prod` clean, `tokenpilot.vsix` (`48.94 KB`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 12 / Phase 12.1 / Subphase 12.1.3 (Phase 12.1 Complete)
- Implemented deterministic local semantic indexing in `apps/tokenpilot/crates/tp-core/src/semantic.rs` (identifier camelCase/snake_case splitting + char-3gram sparse TF-IDF vectors stored in SQLite `semantic_vectors` & `semantic_idf` tables inside `store.rs`) and `semantic.search` JSON-RPC endpoint (`lib.rs`, `webviewHost.ts`).
- Upgraded hybrid retrieval in `retrieval.rs` to fuse Exact AST match + FTS5 BM25 + TF-IDF Cosine Similarity + Dependency Graph edge-degree centrality + 1-hop neighbors, exposing `raw_workspace_tokens_estimate`, `reduction_vs_raw_pct`, and `semantic_matches_count` in `ContextPack` and `App.svelte`.
- Added automated multi-file retrieval & token-reduction benchmark (`local_semantic_retrieval_and_token_reduction_benchmark` verifying `>=45%` token reduction vs. raw repo dump with `100%` definition/caller/test recall).
- Verified `29/29` Rust tests (**91.55%** `cargo llvm-cov`: `semantic.rs` `96.73%`, `retrieval.rs` `93.81%`, `store.rs` `94.21%`), `0` clippy warnings, `cargo audit` clean (`135` deps), `9/9` Vitest tests, `tsc --noEmit` clean, `pnpm audit --prod` clean, `tokenpilot.vsix` (`49.06 KB`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 12 / Phase 12.2 / Subphase 12.2.1
- Built GitNexus-grade 60 FPS HTML5 Canvas Force-Directed Knowledge Graph (`apps/tokenpilot/packages/tp-webview/src/lib/forceGraph.ts`, `components/KnowledgeGraphCanvas.svelte`) with directory-clustered Verlet physics, spatial-grid repulsion, radial cluster glows, curved directional Bezier edges with animated pulse dots, hover spotlight dimming, pointer pan/zoom/node-drag-to-pin, and a live bottom-right Minimap.
- Upgraded `App.svelte` with a non-clipped collapsible hierarchical Folder Explorer (`lib/fileTree.ts` with language badges and symbol counts) and a Slide-Over Code & Neighborhood Inspector (`lib/syntaxHighlight.ts` backed by traversal-guarded `workspace.read_file` JSON-RPC in `tp-core/src/lib.rs` & `webviewHost.ts`).
- Verified `29/29` Rust tests (**90.81%** `cargo llvm-cov`), `0` clippy warnings, `10/10` Vitest tests, `tsc --noEmit` clean, `pnpm audit --prod` (`0` vulns), `tokenpilot.vsix` (`55.88 KB`), live `tokenpilot serve` `:4173` checks, and `secret_scan.py` clean.

### 2026-12-05 — Stage 12 / Phase 12.2 / Subphase 12.2.2
- Upgraded `apps/tokenpilot/packages/tp-webview/src/components/PromptWorkbench.svelte` and added `src/lib/promptDiff.ts` with multi-model estimated token/cost savings meters (`GPT-4o`, `Claude Sonnet`, `Gemini Pro`, `Ollama`), word-level LCS inline visual diff highlights, mandatory-requirement lock chips (with custom pin and one-click missing-clause re-injection), and one-click **"Optimize + Minimal Repo Context Pack"** Markdown bundle export with `avoided_context_tokens` analytics tracking.
- Linked `IntelligencePanel.svelte` directly to `KnowledgeGraphCanvas.svelte` & `App.svelte` (`src/lib/graphOverlay.ts`) so **Explain**, **Blast-Radius Impact**, **RCA**, and **Architecture Drift Review** illuminate impacted/candidate/risky nodes on the graph (`#F43F5E` rose spotlight + dismissible overlay pill) and send structured briefs to the Prompt Workbench.
- Verified `15/15` Vitest tests (`6` files, `promptWorkbench.test.ts`), `tsc --noEmit` clean across all 3 packages, `pnpm audit --prod` (`0` vulns), `tokenpilot.vsix` (`20 files, 61.61 KB`), `29/29` Rust tests (**90.81%** `cargo llvm-cov`), `secret_scan.py` clean, and live `tokenpilot serve` `:4173` RPC checks.

### 2026-12-05 — Stage 12 / Phase 12.2 / Subphase 12.2.3 (Phase 12.2 & Stage 12 Complete)
- Implemented opt-in local Ollama & remote provider HTTP bridge (`apps/tokenpilot/crates/tp-core/src/provider.rs`, `ureq 3.5.2`) exposing `provider.models` and `provider.execute` JSON-RPC endpoints (`lib.rs`, `webviewHost.ts`) with strict privacy gating (loopback Ollama permitted under `local_only == true`; remote OpenAI/Anthropic blocked unless explicitly opted in and within daily budget), pre-dispatch secret redaction, and `measured_provider` SQLite logging (`tests/provider_tests.rs`).
- Upgraded `AnalyticsPanel.svelte` (`src/lib/analyticsCharts.ts`) with responsive SVG Original-vs-Sent-vs-Saved Grouped Bar Chart, Telemetry Distribution Donut, budget progress bar, and live Ollama/Provider Bridge UI; fixed Svelte 5 `untrack` camera effect loop in `KnowledgeGraphCanvas.svelte`, CSS Grid `minmax(0, 1fr)` Explorer viewport containment (`App.svelte`), and favicon (`index.html`).
- Verified `32/32` Rust tests (**90.30%** `cargo llvm-cov`), `0` clippy warnings, `cargo audit` clean (`164` deps), `17/17` Vitest tests (`7` files), `tsc --noEmit` clean, `pnpm audit --prod` (`0` vulns), `tokenpilot.vsix` (`20 files, 65.48 KB`), `secret_scan.py` clean, and Playwright headless E2E across `Explorer (69)` and all 6 tabs on `:4173` (`E2E_ERRORS: []`).

### 2026-12-05 — Stage 13 / Phase 13.1 / Subphase 13.1.1
- Built Godot 4 `Node3D` PBR & HDR Bloom renderer (`apps/road-rush/src/render/renderer_bridge_3d.gd`, `src/render/shaders/wet_asphalt.gdshader`) behind `RRRendererBridge` (`renderer_bridge.gd`) and `Main.tscn` (`Node`), leaving deterministic simulation (`src/sim/`) 100% untouched.
- Added `WorldEnvironment` (`TONE_MAPPER_ACES`, `glow_enabled`, `ProceduralSkyMaterial`, exponential fog), dynamic FOV `ChaseCamera3D`, procedural wet-asphalt PBR puddle/grain/neon-lane spatial shader, raised concrete curbs, metallic guardrails with neon trims, `OmniLight3D` streetlamp pools, and horizon sun.
- Verified `gdlint` clean, `8/8` GUT suites (`22/22` tests, `226` assertions via `test_renderer_3d.gd`), GTX 1650 Ti GPU visual captures, and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.1 / Subphase 13.1.2
- Authored procedural multi-part 3D vehicle assemblies (`apps/road-rush/src/render/vehicle_factory_3d.gd`, `RRVehicleFactory3D`) across all 7 archetypes: aerodynamic `hero` supercar (front splitter, sloped hood, fastback tinted canopy, twin-pylon GT rear spoiler, neon underglow, `SpotLight3D` + additive cones), `coupe`, `sedan`, `truck` (cab + articulated cargo trailer + exhaust stacks), `bus` (wrap windows + roof HVAC pods), `moto` (fairing + fork + centered wheels), and armored `boss` Juggernaut gunship with spinning VTOL rotors.
- Wired archetype-pooled 3D assemblies, wheel rotation proportional to `road_scroll_m`, dynamic brake-light glow, headlight cones, and quality scaling into `renderer_bridge_3d.gd`.
- Verified `gdlint` clean, `8/8` GUT suites (`23/23` tests, `246` assertions), GTX 1650 Ti GPU vehicle lineup & Boss captures (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.1 / Subphase 13.1.3 (Phase 13.1 Complete)
- Built 3D biome & weather director (`apps/road-rush/src/render/environment_director_3d.gd`, `RREnvironmentDirector3D`) wired into `renderer_bridge_3d.gd`: **Synthwave Canyon** (faceted neon mountains, stylized neon palms, tunnel arches), **Cyber Metropolis** (tall neon-window skyscrapers & overhead hologram gantry bridges), and **Storm Overpass** (concrete piers, steel trusses, amber beacons & `reduced_flash`-gated lightning flashes).
- Added real `GPUParticles3D` slanted rain streaks (`RainGPUParticles`) and speed-gated tire road spray (`TireSprayGPUParticles`), plus smooth sky/fog lighting transitions tied to weather, speed, and biome.
- Verified `gdlint` clean, `8/8` GUT suites (`24/24` tests, `257` assertions via `test_renderer_3d.gd`), GTX 1650 Ti GPU screenshots across all 3 biomes (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.2 / Subphase 13.2.1
- Authored `apps/road-rush/src/render/fx_director_3d.gd` (`RRFxDirector3D`) with `ImmediateMesh` curved glowing 3D neon tire/boost ribbons, peripheral speed lines (`>132 km/h`), directional near-miss gold spark bursts, shield shatter crystal bursts, crash debris bursts, pickup shimmer bursts, and `_exit_tree()` GPU resource release.
- Added spring-damped hero body roll & pitch and subtle horizon camera tilt in `renderer_bridge_3d.gd` (`reduced_shake`-gated), `trigger_event`/`reset_fx` in `renderer_bridge.gd`, and `0.35x` near-miss slow-mo punch in `main.gd`.
- Verified `gdlint` clean, `8/8` GUT suites (`25/25` tests, `266` assertions via `test_renderer_3d.gd`), clean GTX 1650 Ti GPU capture (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.2 / Subphase 13.2.2
- Implemented 5-sector `Levels` campaign (`LEVEL_SECTORS`), playable `Mission 1: Dual Control` (mirrored escort wingman with neon quantum tether), `Neon Slalom` illuminated combo gates (`+250 * combo` + combo multiplier), and persistent first-run Onboarding Tutorial (`src/sim/{modes,simulation}.gd`, `src/ui/hud_controller.gd`, `src/main.gd`).
- Upgraded `renderer_bridge_3d.gd` with 3D Dual Control escort & tether beam, Neon Slalom pylons/gates flipping cyan to emerald when cleared, and Boss Escape rotating laser lock reticle + crimson plasma strike beams + HUD caution alert.
- Verified `gdlint` clean, `8/8` GUT suites (`27/27` tests, `276` assertions), GTX 1650 Ti GPU captures (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.2 / Subphase 13.2.3 (Phase 13.2 & Stage 13 Complete)
- Styled custom neon arcade HUD (`apps/road-rush/src/ui/hud_theme.gd`, `hud_controller.gd`) with `StyleBoxFlat` glowing borders, radial Speedometer dial, `MISSION`/`SECTOR` pills, RAGE boost gauge, rounded touch steer pads, and animated floating popups.
- Added live 3D rotating Turntable Garage showcase (`renderer_bridge_3d.gd`, `main.gd`) and continuous speed-linked dual-harmonic engine-RPM synthesizer (`sfx_engine.gd`).
- Verified `gdlint` clean, `8/8` GUT suites (`28/28` tests, `283` assertions via `test_renderer_3d.gd`), GTX 1650 Ti GPU screenshots across Title, 3D Turntable Garage, and Gameplay (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.1 / Subphase 13.1.1
- Built Godot 4 `Node3D` PBR & HDR Bloom renderer (`apps/road-rush/src/render/renderer_bridge_3d.gd`, `src/render/shaders/wet_asphalt.gdshader`) behind `RRRendererBridge` (`renderer_bridge.gd`) and `Main.tscn` (`Node`), leaving deterministic simulation (`src/sim/`) 100% untouched.
- Added `WorldEnvironment` (`TONE_MAPPER_ACES`, `glow_enabled`, `ProceduralSkyMaterial`, exponential fog), dynamic FOV `ChaseCamera3D`, procedural wet-asphalt PBR puddle/grain/neon-lane spatial shader, raised concrete curbs, metallic guardrails with neon trims, `OmniLight3D` streetlamp pools, and horizon sun.
- Verified `gdlint` clean, `8/8` GUT suites (`22/22` tests, `226` assertions via `test_renderer_3d.gd`), GTX 1650 Ti GPU visual captures, and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.1 / Subphase 13.1.2
- Authored procedural multi-part 3D vehicle assemblies (`apps/road-rush/src/render/vehicle_factory_3d.gd`, `RRVehicleFactory3D`) across all 7 archetypes: aerodynamic `hero` supercar (front splitter, sloped hood, fastback tinted canopy, twin-pylon GT rear spoiler, neon underglow, `SpotLight3D` + additive cones), `coupe`, `sedan`, `truck` (cab + articulated cargo trailer + exhaust stacks), `bus` (wrap windows + roof HVAC pods), `moto` (fairing + fork + centered wheels), and armored `boss` Juggernaut gunship with spinning VTOL rotors.
- Wired archetype-pooled 3D assemblies, wheel rotation proportional to `road_scroll_m`, dynamic brake-light glow, headlight cones, and quality scaling into `renderer_bridge_3d.gd`.
- Verified `gdlint` clean, `8/8` GUT suites (`23/23` tests, `246` assertions), GTX 1650 Ti GPU vehicle lineup & Boss captures (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.1 / Subphase 13.1.3 (Phase 13.1 Complete)
- Built 3D biome & weather director (`apps/road-rush/src/render/environment_director_3d.gd`, `RREnvironmentDirector3D`) wired into `renderer_bridge_3d.gd`: **Synthwave Canyon** (faceted neon mountains, stylized neon palms, tunnel arches), **Cyber Metropolis** (tall neon-window skyscrapers & overhead hologram gantry bridges), and **Storm Overpass** (concrete piers, steel trusses, amber beacons & `reduced_flash`-gated lightning flashes).
- Added real `GPUParticles3D` slanted rain streaks (`RainGPUParticles`) and speed-gated tire road spray (`TireSprayGPUParticles`), plus smooth sky/fog lighting transitions tied to weather, speed, and biome.
- Verified `gdlint` clean, `8/8` GUT suites (`24/24` tests, `257` assertions via `test_renderer_3d.gd`), GTX 1650 Ti GPU screenshots across all 3 biomes (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.2 / Subphase 13.2.1
- Authored `apps/road-rush/src/render/fx_director_3d.gd` (`RRFxDirector3D`) with `ImmediateMesh` curved glowing 3D neon tire/boost ribbons, peripheral speed lines (`>132 km/h`), directional near-miss gold spark bursts, shield shatter crystal bursts, crash debris bursts, pickup shimmer bursts, and `_exit_tree()` GPU resource release.
- Added spring-damped hero body roll & pitch and subtle horizon camera tilt in `renderer_bridge_3d.gd` (`reduced_shake`-gated), `trigger_event`/`reset_fx` in `renderer_bridge.gd`, and `0.35x` near-miss slow-mo punch in `main.gd`.
- Verified `gdlint` clean, `8/8` GUT suites (`25/25` tests, `266` assertions via `test_renderer_3d.gd`), clean GTX 1650 Ti GPU capture (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.2 / Subphase 13.2.2
- Implemented 5-sector `Levels` campaign (`LEVEL_SECTORS`), playable `Mission 1: Dual Control` (mirrored escort wingman with neon quantum tether), `Neon Slalom` illuminated combo gates (`+250 * combo` + combo multiplier), and persistent first-run Onboarding Tutorial (`src/sim/{modes,simulation}.gd`, `src/ui/hud_controller.gd`, `src/main.gd`).
- Upgraded `renderer_bridge_3d.gd` with 3D Dual Control escort & tether beam, Neon Slalom pylons/gates flipping cyan to emerald when cleared, and Boss Escape rotating laser lock reticle + crimson plasma strike beams + HUD caution alert.
- Verified `gdlint` clean, `8/8` GUT suites (`27/27` tests, `276` assertions), GTX 1650 Ti GPU captures (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 13 / Phase 13.2 / Subphase 13.2.3 (Phase 13.2 & Stage 13 Complete)
- Styled custom neon arcade HUD (`apps/road-rush/src/ui/hud_theme.gd`, `hud_controller.gd`) with `StyleBoxFlat` glowing borders, radial Speedometer dial, `MISSION`/`SECTOR` pills, RAGE boost gauge, rounded touch steer pads, and animated floating popups.
- Added live 3D rotating Turntable Garage showcase (`renderer_bridge_3d.gd`, `main.gd`) and continuous speed-linked dual-harmonic engine-RPM synthesizer (`sfx_engine.gd`).
- Verified `gdlint` clean, `8/8` GUT suites (`28/28` tests, `283` assertions via `test_renderer_3d.gd`), GTX 1650 Ti GPU screenshots across Title, 3D Turntable Garage, and Gameplay (`GPU_EXIT=0`), and `secret_scan.py` clean.

### 2026-12-05 — Stage 14 / Phase 14.1 / Subphase 14.1.1
- Completed live UTF-8 `package:ffi` marshaling in [`apps/chrono/lib/core/chrono_ffi_native.dart`](apps/chrono/lib/core/chrono_ffi_native.dart) (`evalJsonIfAvailable` / `dispatchOp` calling compiled `chrono_core` `chrono_dispatch_json` + `chrono_free_string`), with matching [`chrono_ffi_stub.dart`](apps/chrono/lib/core/chrono_ffi_stub.dart) for Web parity.
- Extended Rust [`chrono-core/src/store.rs`](apps/chrono/rust/chrono-core/src/store.rs) and [`lib.rs`](apps/chrono/rust/chrono-core/src/lib.rs) with `hour`/`rdates` schema migration, `preferences` table, `store_replace`, `pref_get`/`pref_set`/`pref_list`, and `exdates`/`rdates`/`max_instances` support in `rrule_expand`.
- Built cross-platform persistent [`chrono_storage*.dart`](apps/chrono/lib/data/chrono_storage.dart) (`sqlite-ffi` + atomic `json-file` fallback on native IO; `window.localStorage` via `dart:js_interop` on Web) wired into [`chrono_repository.dart`](apps/chrono/lib/data/chrono_repository.dart) & [`main.dart`](apps/chrono/lib/main.dart) for events, tasks, themes, font scale, weekends, and start-of-week persistence.
- Built [`ChronoRRuleEngine`](apps/chrono/lib/core/rrule_engine.dart) for full RFC 5545 `RRULE` + `EXDATE` + `RDATE` expansion (live native FFI + pure-Dart Web parity) wired into calendar views and New Event recurrence selector.
- Verified `cargo test` (`7/7`), `cargo audit` (`0/40` CVEs), `cargo clippy -- -D warnings`, `cargo llvm-cov` (**91.62%**), `flutter analyze`, `flutter test --coverage` (`5/5`, **93.22%** Dart LCOV `1279/1372`), `flutter build web --release`, and `secret_scan.py` clean.

### 2026-12-05 — Stage 14 / Phase 14.1 / Subphase 14.1.2
- Built natural-language event/task parser ([`nl_parser.dart`](apps/chrono/lib/core/nl_parser.dart), `ChronoNlParser`) supporting relative/explicit dates, times & durations (`"2:30pm for 45m"`), recurrences (`"every 2 weeks on fri"`, `"every weekday"`), `#category`, `@location`, `!reminder`, and kind prefixes, wired with live preview directly into [`calendar_views.dart`](apps/chrono/lib/features/views/calendar_views.dart).
- Built constrained-height rich [`EventEditorSheet`](apps/chrono/lib/features/planner/event_editor_sheet.dart) supporting start/end dates & times, all-day toggle, 5 color-coded `ChronoCategories` (`Work`, `Personal`, `Holidays`, `Health`, `Focus`), visual RFC 5545 `RRULE` builder, one-click `EXDATE` skip occurrence, reminders, location, notes, and delete; extended [`store.rs`](apps/chrono/rust/chrono-core/src/store.rs) + [`chrono_storage_io.dart`](apps/chrono/lib/data/chrono_storage_io.dart) with `meta_json` persistence.
- Built 6 toggleable Regional Holiday Packs ([`holiday_packs.dart`](apps/chrono/lib/core/holiday_packs.dart): `US`, `IN`, `UK`, `EU`, `JP`, `ISO`) surfaced in [`planner_and_studio.dart`](apps/chrono/lib/features/planner/planner_and_studio.dart), calendar date cells, and business-day calculations in [`intelligence_views.dart`](apps/chrono/lib/features/calculators/intelligence_views.dart).
- Verified `cargo audit` (0/40 CVEs), `cargo clippy -- -D warnings`, `cargo llvm-cov` (**91.60%**), `flutter analyze` clean, `flutter test --coverage` (`6/6`, **92.06%** Dart LCOV `1821/1978`), `flutter build web --release`, and `secret_scan.py` clean.

### 2026-12-05 — Stage 14 / Phase 14.1 / Subphase 14.1.3 (Phase 14.1 Complete)
- Built local reminder engine ([`reminder_queue.dart`](apps/chrono/lib/core/reminder_queue.dart), `ChronoReminderEngine`) evaluating upcoming/due notifications with persistent dismissal keys and wired an interactive In-App Reminder Banner + bell badge into [`main.dart`](apps/chrono/lib/main.dart).
- Built cross-platform `.ics`/`.json`/`.csv` file export & import (`ChronoFileService` in [`chrono_file_io_native.dart`](apps/chrono/lib/data/chrono_file_io_native.dart) + Blob download/file-picker in [`chrono_file_io_web.dart`](apps/chrono/lib/data/chrono_file_io_web.dart)) wired into [`planner_and_studio.dart`](apps/chrono/lib/features/planner/planner_and_studio.dart).
- Built honest opt-in CalDAV HTTP sync adapter (`CalDavSyncEngine` in [`caldav_adapter_contract.dart`](apps/chrono/lib/data/caldav_adapter_contract.dart), IO `HttpClient` + Web `fetch`) with URL/auth validation, explicit `idle`/`connecting`/`success`/`offline`/`error` states, transient password handling (never stored), and `VCALENDAR` import.
- Verified `flutter analyze` clean, `flutter test --coverage` (`8/8` passed, **90.28%** Dart LCOV `2025/2243`), `flutter build web --release` cleanly compiled, and `secret_scan.py` clean.

### 2026-12-05 — Stage 14 / Phase 14.2 / Subphase 14.2.1
- Upgraded all 8 curated themes (`Aurora`, `Glass`, `Neon`, `Minimal`, `Nature`, `Pastel`, `Dark Pro`, `Classic`) in [`chrono_themes.dart`](apps/chrono/lib/theme/chrono_themes.dart) with multi-stop `backgroundGradient` palettes, crisp hairline borders, `FontFeature.tabularFigures()` typography (with full `Typography.material2021().englishLike` scaling geometry), theme-adaptive `CardThemeData`/`ChipThemeData`/`InputDecorationTheme`/`NavigationBarThemeData`, and exact WCAG 2.1 contrast calculation (`contrastRatio`).
- Created [`chrono_surfaces.dart`](apps/chrono/lib/theme/chrono_surfaces.dart) (`ChronoAtmosphericBackground` + `ChronoGlassPanel` with `BackdropFilter` blur) wired into `AnimatedTheme` in [`main.dart`](apps/chrono/lib/main.dart) and Theme Studio in [`planner_and_studio.dart`](apps/chrono/lib/features/planner/planner_and_studio.dart) with color swatch chips and live WCAG AA contrast badges.
- Verified `flutter analyze` clean, `9/9` Flutter tests (**90.76%** Dart LCOV `2141/2359` including `>=4.5:1` WCAG AA check across all 8 themes), `flutter build web --release`, and `secret_scan.py` clean.

### 2026-12-05 — Stage 14 / Phase 14.2 / Subphase 14.2.2
- Rebuilt [`calendar_views.dart`](apps/chrono/lib/features/views/calendar_views.dart) into a responsive 3-pane adaptive workspace (`1440x900` simultaneous 3-pane; `800x600` & `390x844` collapsible drawers, `Flexible` AppBar title in [`main.dart`](apps/chrono/lib/main.dart)).
- Created [`calendar_sidebars.dart`](apps/chrono/lib/features/views/calendar_sidebars.dart) (`CalendarLeftSidebar`: interactive Mini-Month, 5 Color Category Filters, 6 Holiday Pack toggles, Upcoming Deadlines; `CalendarDayInspector`: ISO-8601/Julian/Hijri/Hebrew coordinate badges, Day Agenda & tap-to-edit) and [`moon_phase_painter.dart`](apps/chrono/lib/features/views/moon_phase_painter.dart) (`MoonPhasePainter` `CustomPainter` + `ChronoMoonPhaseBadge`).
- Fixed Month-view vertical clipping completely with proportional `LayoutBuilder` 6-row responsive cells, color-coded pills, continuous multi-day spanning bars, crimson `current-time-line` indicator in Day/Week/Workweek, and tap-hour-slot quick creation (`initialHour` in [`event_editor_sheet.dart`](apps/chrono/lib/features/planner/event_editor_sheet.dart)).
- Verified `flutter analyze` clean, `flutter test --coverage` (`9/9` passed, zero RenderFlex overflows across `1440x900`, `800x600`, `390x844`), `flutter build web --release`, and `secret_scan.py` clean.

### 2026-12-05 — Stage 14 / Phase 14.2 / Subphase 14.2.3 (Phase 14.2 & Stage 14 Complete)
- Built [`intelligence_charts.dart`](apps/chrono/lib/features/calculators/intelligence_charts.dart) with interactive `DstTimelineDiagramCard` (`CalendarDelta` vs `ExactDuration` custom painter), `WeekdayDistributionChart` (`CustomPainter` bar chart), and `ChronoMoonDialCard` (29.53-day orbital dial + `MoonPhasePainter`), wired into [`intelligence_views.dart`](apps/chrono/lib/features/calculators/intelligence_views.dart) with responsive constrained policy dropdowns.
- Built [`timezone_heatmap.dart`](apps/chrono/lib/features/planner/timezone_heatmap.dart) (`WorldTimezoneHeatmapCard`) featuring a 24-hour (`00..23 UTC`) multi-city business-hours overlap grid with emerald Golden Hour detection and clickable UTC slot sync, wired into [`planner_and_studio.dart`](apps/chrono/lib/features/planner/planner_and_studio.dart).
- Verified `flutter analyze` clean, `flutter test --coverage` (`10/10` tests passed, **91.61%** Dart LCOV `2742/2993`, zero RenderFlex overflow across `1440x900`, `800x600`, and `390x844`), `flutter build web --release`, `secret_scan.py` clean, and live Playwright Chrome visual E2E inspection (`E2E_ERRORS: []`) across Aurora, Neon, Calculators, Planner 24h Heatmap, and Mobile `390x844`.

### 2026-12-05 — Stage 15 / Phase 15.1 / Subphase 15.1.1
- Authored [`docs/V2_AUDIT_REPORT.md`](docs/V2_AUDIT_REPORT.md) after full ecosystem V2 re-verification across all 3 apps and `platform/` tooling:
  - Security: `tooling/secret_scan.py` = `0` findings across repo; `cargo audit` = `0` CVEs (`164` TokenPilot crates, `40` Chrono crates); `pnpm audit --prod` = `0` vulnerabilities; `0` cross-app vertical isolation leaks.
  - Coverage & Tests: TokenPilot (`32/32` Rust **90.30%**, `17/17` Vitest), Road Rush (`gdlint` clean, `8/8` GUT suites / `28` tests / `283` asserts), Chrono (`7/7` Rust **91.60%**, `10/10` Flutter **91.61%** Dart LCOV), and Platform (`15/15` pytest **94%** cov).
  - Visual Audit: Confirmed live V2 screenshots across TokenPilot (`Graph`/`Prompt`/`Analytics`), Road Rush (`Gameplay`/`Garage`), and Chrono (`Aurora`/`Glass`/`Calculators`/`Planner Heatmap`/`Mobile 390x844`).

### 2026-12-05 — Stage 15 / Phase 15.1 / Subphase 15.1.2 (Stage 15 & V2 Upgrade Complete)
- Raised Linux LLVM coverage headroom locally (`apps/chrono/rust/chrono-core/tests/reference_vectors.rs` **92.23%**, `apps/tokenpilot/crates/tp-core/tests/provider_tests.rs` **91.97%** `32/32` Rust, `apps/chrono/test/date_math_and_repo_test.dart` **92.01%** Dart LCOV `11/11`) and fixed `.github/workflows/ci-chrono.yml` / `apps/chrono/.github/workflows/ci.yml` (`cargo build --release` before Flutter LCOV) and `apps/tokenpilot/.github/workflows/ci.yml` (`pnpm run package` without duplicate `--out`).
- Verified live multi-platform GitHub Actions GREEN across `universal-apps`: `TokenPilot CI & Release` (`47489550656`, 6/6 jobs), `Road Rush CI & Release` (`47482979510`, 7/7 jobs), `Chrono CI & Release` (`47487729927`, 8/8 jobs), `CI Platform & Governance` (`47487729898`), `Master All-App CI/CD` (`47487729906`), and `Publish Standalone Repositories` (`47489550641`).
- Published all 3 V2 standalone repos via `platform/repository-publisher/publisher.py --owner dayashimoga --execute` (`tokenpilot` -> `46e13330`, `road-rush` -> `9a9bdf16`, `chrono` -> `cf127b6e`), proved second-pass `skipped-unchanged` idempotency across all 3, and confirmed all 3 standalone GitHub Actions runs GREEN (`47489580351`, `47488522009`, `47488546345`).
- Synchronized [`docs/PROJECT_WALKTHROUGH.md`](docs/PROJECT_WALKTHROUGH.md), [`docs/PROJECT_STATUS.md`](docs/PROJECT_STATUS.md), [`docs/REQUIREMENT_TRACEABILITY.md`](docs/REQUIREMENT_TRACEABILITY.md), [`TODO.md`](TODO.md), and [`tooling/token_ledger.jsonl`](tooling/token_ledger.jsonl).

### 2026-12-05 — CI All-App Artifact Build & Release Attachment Fix (`b1b0ea7`, `e2a6e07`)
- Fixed [`ci-master.yml`](.github/workflows/ci-master.yml) so `push` on `main` builds and tests all 3 enabled apps (`road-rush`, `chrono`, `tokenpilot`) instead of running only the last commit's diff and skipping untouched apps (and fixed PR change detection to diff against `origin/<base_ref>...HEAD`).
- Updated [`ci-tokenpilot.yml`](.github/workflows/ci-tokenpilot.yml) (`e2a6e07`) to copy packaged `packages/tp-extension/tokenpilot.vsix` into `dist/tokenpilot-vscode-extension/` (`67,068` bytes).
- Updated [`release-apps.yml`](.github/workflows/release-apps.yml) to download built workflow artifacts (`actions/download-artifact@v4`) and attach `files: release-assets/**/*` to GitHub Releases.
- Added standalone artifact uploads (`actions/upload-artifact@v4`) to [`apps/road-rush/.github/workflows/ci.yml`](apps/road-rush/.github/workflows/ci.yml) (`road-rush-linux-standalone`, `47515659933`), [`apps/chrono/.github/workflows/ci.yml`](apps/chrono/.github/workflows/ci.yml) (`chrono-web-and-ffi-standalone`, `47515686768`), and [`apps/tokenpilot/.github/workflows/ci.yml`](apps/tokenpilot/.github/workflows/ci.yml) (`tokenpilot-cli-and-vsix-standalone`, `47515715383`).
- Verified live `Master All-App CI/CD` run **`47516828647`** (`e2a6e07`) **`completed / success`** with all **17 / 17 artifacts** uploaded across Road Rush (6), Chrono (7), and TokenPilot (4).

### 2026-12-05 — TokenPilot VSIX UX, Stdio MCP Server & Auto-Discovery Upgrade
- Closed VSIX usability and agent-integration gaps identified in real Antigravity IDE testing:
  - Added native `tokenpilot mcp` command (`apps/tokenpilot/crates/tp-cli/src/mcp.rs`) + Node stdio MCP entrypoint (`apps/tokenpilot/packages/tp-mcp/src/index.ts`) exposing all 16 tools.
  - Upgraded `apps/tokenpilot/packages/tp-extension/` (`rpcClient.ts` `resolveCoreBinaryPath` + `CoreClientManager` `:4173` HTTP daemon fallback, clickable `StatusTreeProvider`, `view/title` + `viewsWelcome` + `editor/context` menus, `tokenpilot.installMcpConfig`, `tokenpilot.contextPackSelection`, `tokenpilot.indexWorkspace`, and complete extension `README.md`).
  - Re-verified Rust (`34/34`, **91.91%** `llvm-cov`, `clippy`/`audit` clean), TypeScript/Vitest (`19/19`, `pnpm audit`/`tsc` clean), live Rust & Node MCP stdio roundtrips, `tokenpilot.vsix` (`73.45 KB`), `15/15` platform pytest, and `secret_scan.py` clean.

### 2026-12-05 — TokenPilot UX, Graph Stability, Prompt Grammar & Dark UI Polish (`v0.1.2`)
- Fixed `IndexStatusSummary` fields (`files_total`/`symbols_total`/`edges_total`), eliminated `KnowledgeGraphCanvas` hover strobe flicker, added Scope folder filter + `1..6` workflow tabs + `"How It Saves"` guide bar in `App.svelte`, fixed global obsidian CSS across `IntelligencePanel`/`PromptWorkbench`, and upgraded `prompt.rs` grammar/filler/run-on compression + `AI Rewrite (Ollama)` (`v0.1.2` VSIX `76.07 KB`, **91.96%** Rust `llvm-cov`, `20/20` Vitest, Playwright Chrome E2E clean).

### 2026-12-20 — Universal-Apps V3 (`24/24`, `6bb3239`..`2b4796e`)
- Completed all 24 subphases across Stages `16 -> 20 -> 21 -> 22 -> 17 -> 18 -> 19` (`docs/PROJECT_STATUS_V3.md`):
  - Aligned versions to `0.2.0`, added `ledger_audit.py`, `_reusable-godot-game.yml`, 30-day artifact retention, and Antigravity rules mirrored to `.cursorrules`.
  - Added 3 new independent Godot 4.3 games: `apps/aether-drift/`, `apps/circuit-breaker/`, and `apps/orbital-foundry/` (`6` registered apps total).
  - Upgraded TokenPilot V3 (Dart/GDScript Tree-sitter ASTs, 4-target bundled `.vsix` CI, `verifyAndInjectMcpRules`), Chrono V3 (`wasm32` core, IndexedDB, local notifications), and Road Rush V3 (hit-stop/springs/Doppler, DRS profiler, SSIM CI gate).

### 2026-12-20 — Games V4 Polish & Playability Overhaul (`14/14`, `fc0b630`)
- Completed all 14 subphases across `circuit-breaker`, `orbital-foundry`, and `aether-drift` (`129,000 / 186,000` est. tok, `docs/PROJECT_STATUS_GAMES_V4.md`):
  - **Circuit Breaker:** Isolated `tilt_shift_dof.gdshader` to `layer=0` / crisp HUD on `layer=10`, added Reactor Node & BFS copper shader, Action Dock + upgrade draft/retry loop, procedural Hero Mech & Virus Drone rigs, Bezier intent arcs, knockback preview badges, conduit sparks, and Turn 1 onboarding.
  - **Orbital Foundry:** Moved `OF1:` Base64 into Blueprint modal, added segmented Par bars + Part Dock, draggable contraption gizmos with dirty-only 3-color trajectory arcs, molten spark trail, launcher recoil, crimson `X` collision marker, 3-Star Victory modal, and `OF-01` diegetic hint (`OF-01..05` verified).
  - **Aether Drift:** Added obsidian-crimson Void Abyss + `#F43F5E` plasma rail, pooled Static Barrier Gates, Phase-Dash (`SHIFT`/`RMB`) slice-through bonus & cooldown, `1,000m` BPM escalation (`120 -> 132 -> 145`), `SIGNAL LOST` retry overlay, converging circular BPM beat ring + gold `PERFECT` core flash, Anchor #1 `0.2x` slow-mo onboarding, floating pooled Beat Grade Popups, bottom Momentum + Dash dock, articulated cyber-glider + multiplier ribbon trail, plucked plasma catenary tether, 3-layer `MultiMeshInstance3D` lit-window skyline (`#090D1E` fog), velocity camera lead-ahead/FOV, and synth kick/chords/action SFX.
  - **Verification:** `gdlint` clean across all 3 games, GUT `22/22` suites (`48/48` tests, `1,120` asserts), CPU headless `p99 <= 0.489ms`, GPU SSIM `>= 0.999374` (`7/7` scenes), `pytest 17/17`, `secret_scan`=0, `0` isolation leaks, and Master CI `50616227742` green (`60/60` active jobs).
- Enabled `enable_visual_ssim: true` across `.github/workflows/ci-circuit-breaker.yml`, `.github/workflows/ci-orbital-foundry.yml`, and `.github/workflows/ci-aether-drift.yml`.
