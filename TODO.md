# TODO Backlog (Append-Only)

Never delete completed items; mark `[x]` with completion subphase ID and evidence date.

## Stage 0 — Engineering Foundation
- [x] `S0-P0.1-SP0.1.1` Initialize monorepo skeleton, core architecture, requirements, platform matrix, ADRs, status ledger (2026-12-04)
- [x] `S0-P0.1-SP0.1.2` Author Global Engineering Contract, Security policy, Test Strategy, DoR/DoD, Requirement Traceability Matrix, Token-Efficiency Guide (2026-12-04)
- [x] `S0-P0.2-SP0.2.1` Configure Antigravity `AGENTS.md`, `.agents/skills/`, and `agents/` specialized role definitions (2026-12-04)
- [x] `S0-P0.2-SP0.2.2` Configure Antigravity local engineering plugin & lifecycle hooks (`.agents/plugins/appsuite-eng/`) (2026-12-04)
- [x] `S0-P0.3-SP0.3.1` Implement `platform/app-registry` and `platform/app-scaffolder` with unit tests (2026-12-04)
- [x] `S0-P0.3-SP0.3.2` Implement `platform/build-orchestrator`, `test-orchestrator`, and `repository-publisher` with dry-run tests (2026-12-04)
- [x] `S0-P0.4-SP0.4.1` Create GitHub repos (`universal-apps`, `road-rush`, `chrono`, `tokenpilot`) & issue/PR templates (2026-12-04)
- [x] `S0-P0.4-SP0.4.2` Implement master, per-app, reusable, release, and subtree-publish GitHub Actions workflows (2026-12-04)
- [x] `S0-P0.5-SP0.5.1` Validate future-app registry scaffolding, standalone publishing, and Stage 0 gate sign-off (2026-12-04)

## Stages 1–3 — TokenPilot
- [x] `S1-P1.1-SP1.1.1` Author TokenPilot requirements, technical architecture, SQLite/FTS5 schema, security/privacy spec, and GitNexus-inspired UI spec (2026-12-04)
- [x] `S1-P1.2-SP1.2.1` Scaffold Rust workspace (`tp-core`, `tp-cli`) + pnpm workspace (`tp-extension`, `tp-webview`, `tp-mcp`) + stdio RPC bridge (2026-12-04)
- [x] `S1-P1.3-SP1.3.1` Implement Tree-sitter AST indexing, SQLite/FTS5 store, Git incremental invalidation, and >90% tests (2026-12-04)
- [x] `S1-P1.4-SP1.4.1` Implement knowledge graph engine and hybrid retrieval/context optimization (2026-12-04)
- [x] `S1-P1.5-SP1.5.1` Implement persistent memory & Svelte Webview dashboard (graph, memory, status) + UI/extension tests (2026-12-04)

## Stage 2 — TokenPilot Prompt & Context Intelligence
- [x] `S2-P2.1-SP2.1.1` Prompt capture, requirement/constraint/exclusion extraction, and tokenizer-backed compression (`conservative`/`balanced`/`aggressive`) + retention benchmarks (2026-12-04)
- [x] `S2-P2.2-SP2.2.1` Side-by-side Prompt Workbench UI, audit history, analytics dashboard, privacy/budget controls & MCP/CLI routing (2026-12-04)

## Stage 3 — TokenPilot Development Intelligence
- [x] `S3-P3.1-SP3.1.1` Change-impact blast-radius, code explanation, RCA/issue memory, architecture-drift, refactoring/security review, focused test selection & model/local-LLM routing (2026-12-04)
- [x] `S3-P3.2-SP3.2.1` Full Dev Intelligence UI integration, performance/security audit, and TokenPilot release readiness (2026-12-04)
- [x] Stage 2: Prompt & Context Intelligence (capture, extraction, compression, tokenizers, benchmarks, MCP, analytics/privacy) (2026-12-04)
- [x] Stage 3: Development Intelligence (explanation, traceability, impact, bug/RCA, refactoring/review, test selection, audit) (2026-12-04)

## Stages 4–6 — Road Rush
- [x] `S4-P4.1-SP4.1.1` Road Rush Foundation: Godot 4.3 setup, decoupled 60 Hz sim core, fair-corridor traffic invariant, input normalizer, neon 2.5D RendererBridge & HUD (`11/11` GUT tests, `gdlint` clean) (2026-12-04)
- [x] `S4-P4.2-SP4.2.1` Road Rush Gameplay Expansion: procedural modes (Endless/Levels/Missions/Time Trials), garage upgrades, weather/lighting FX, SFX/haptics, ghost replay & accessibility settings (`20/20` GUT tests, SHA-256 saves, 60 FPS frame budget) (2026-12-04)
- [x] Stage 4: Foundation (architecture, neon/2.5D visual system, road/camera, input/physics, traffic/collision) (2026-12-04)
- [x] Stage 5: Gameplay (procedural gen, scoring/difficulty, modes/missions, garage, weather/FX, audio/haptics, HUD/persistence) (2026-12-04)
- [x] Stage 6: Release (simulation/balance, UI/perf/accessibility audits, multi-platform packaging & validation) (2026-12-04)

## Stages 7–9 — Chrono
- [x] `S7-P7.1-SP7.1.1` Chrono Date Engine Foundation: Flutter + Rust `chrono-core`, strict Calendar vs. Exact arithmetic, multi-calendars, IANA DST, workdays, patterns, RRULE/ICS & reference vectors (`91.30%` llvm-cov, `flutter test` pass) (2026-12-04)
- [x] `S7-P7.2-SP7.2.1` Chrono Productivity, SQLite Store, 9 Calendar Views, 8 Themes & Multi-TZ/Calc/Sync UI (`90.88%` Rust cov, `91.13%` Dart cov, Web release build pass) (2026-12-04)
- [x] Stage 7: Date Engine (Rust core, leap/month-end, calendar vs elapsed arithmetic, working days, TZ/DST/RRULE, reference tests) (2026-12-04)
- [x] Stage 8: Calendar & Intelligence (Flutter views, unlimited nav, comparisons, patterns, timelines, specialized calculators) (2026-12-04)
- [x] Stage 9: Productivity & Release (events/tasks/holidays, TZ planner, 8 themes/widgets, ICS/sync, audits & packaging) (2026-12-04)

## Stage 10 — Ecosystem Audit
- [x] `S10-P10.1-SP10.1.1` End-to-end multi-app, standalone repo, CI/release, security, and recovery audit (2026-12-04)
- [x] Stage 10: End-to-end multi-app, standalone repo, CI/release, security, and recovery audit (2026-12-04)

## Stage 11 — Foundation Hardening, Security & Live CI Proof (V2)
- [x] `S11-P11.1-SP11.1.1` Patch `RUSTSEC-2026-0459` (`libsqlite3-sys >= 0.39.0`), audit crates & author `ADR-0003` (`chrono`/`chrono-tz` -> `jiff`) (2026-12-05)
- [x] `S11-P11.1-SP11.1.2` Add `cargo audit`, `pnpm audit --prod`, & coverage gates in CI; verify live multi-platform GitHub Actions green runs (2026-12-05)
- [x] `S11-P11.1-SP11.1.3` Add standalone app CI workflow templates & sync `PROJECT_STATUS.md` commit SHAs (2026-12-05)

## Stage 12 — TokenPilot v2: Live Server, GitNexus Graph & End-to-End Token Saver
- [x] `S12-P12.1-SP12.1.1` Implement local HTTP/WebSocket daemon (`tp-cli serve`) + auto-switching `bridge.ts` (2026-12-05)
- [x] `S12-P12.1-SP12.1.2` Add IDE `FileSystemWatcher` auto-indexing & `tokenpilot hooks install` Git hooks (2026-12-05)
- [x] `S12-P12.1-SP12.1.3` Implement local semantic n-gram TF-IDF vector index & >=45% token-reduction benchmark (2026-12-05)
- [x] `S12-P12.2-SP12.2.1` Build GitNexus-grade 60 FPS Force-Directed Canvas Knowledge Graph & fix Explorer clipping (2026-12-05)
- [x] `S12-P12.2-SP12.2.2` Upgrade Pre-Submit Prompt Studio (cost gauges, inline diff, lock chips) & graph-linked Review/Refactor overlays (2026-12-05)
- [x] `S12-P12.2-SP12.2.3` Add opt-in Ollama/provider measured token adapter, rich analytics charts & Playwright visual E2E proof (2026-12-05)

## Stage 13 — Road Rush v2: Realistic 3D/Shaders, Sculpted Cars, Environments & Arcade Juice
- [x] `S13-P13.1-SP13.1.1` Build Godot 4 `Node3D` PBR wet-asphalt/bloom renderer behind `RendererBridge` (2026-12-05)
- [x] `S13-P13.1-SP13.1.2` Build sculpted multi-part 3D cars, spinning wheels, headlight cones, brake lights & Boss Juggernaut (2026-12-05)
- [x] `S13-P13.1-SP13.1.3` Add 3 dynamic roadside biomes (Canyon, Cyber Metropolis, Storm Overpass) & `GPUParticles3D` weather (2026-12-05)
- [x] `S13-P13.2-SP13.2.1` Add spring body roll/pitch, curved 3D light ribbons, sparks, near-miss slow-mo & shield shatter (2026-12-05)
- [x] `S13-P13.2-SP13.2.2` Implement 5-sector Levels, Dual Control mission, Boss Escape lock-on, Neon Slalom & onboarding tutorial (2026-12-05)
- [x] `S13-P13.2-SP13.2.3` Build custom neon arcade HUD, 3D turntable Garage, RPM synth audio & GPU visual verification (2026-12-05)

## Stage 14 — Chrono v2: Luxury 8-Theme UI, 3-Pane Calendar, Real Persistence & Live FFI
- [x] `S14-P14.1-SP14.1.1` Complete live UTF-8 `dart:ffi`, persistent SQLite/web `ChronoRepository` & full `RRULE`/`EXDATE` expansion (2026-12-05)
- [x] `S14-P14.1-SP14.1.2` Add natural-language quick-add, rich Event/Task Editor & Regional Holiday Packs (US/IN/UK/EU/JP/ISO) (2026-12-05)
- [x] `S14-P14.1-SP14.1.3` Wire local reminder banner queue, file `.ics`/`.json`/`.csv` I/O & opt-in CalDAV sync adapter (2026-12-05)
- [x] `S14-P14.2-SP14.2.1` Upgrade 8-theme visual system (Aurora..Classic gradients, glassmorphism, typography & WCAG AA checks) (2026-12-05)
- [x] `S14-P14.2-SP14.2.2` Rebuild responsive 3-pane Calendar layout (Mini-Month, zero-cutoff 6-row Month, multi-day bars, Day Inspector) (2026-12-05)
- [x] `S14-P14.2-SP14.2.3` Build DST Timeline diagram, Moon/Weekday custom charts, 24h TZ overlap heatmap & multi-viewport visual E2E (2026-12-05)

## Stage 15 — V2 Production Readiness, Visual Sign-Off & Standalone Sync
- [x] `S15-P15.1-SP15.1.1` Full V2 security (`0` audit vulns), >90% coverage, cross-app isolation & visual screenshot audit (2026-12-05)
- [x] `S15-P15.1-SP15.1.2` Live multi-platform CI proof, V2 standalone subtree publish & doc synchronization (2026-12-05)

## Stages 16–22 — Universal-Apps V3 & 3-Game Expansion (`24/24`)
- [x] `SP16.1.1..SP16.1.3` Platform hardening: `0.2.0` alignment, `ledger_audit.py`, Antigravity rules/`.cursorrules`, `_reusable-godot-game.yml`, 30-day artifact retention (2026-12-20)
- [x] `SP17.1.1..SP17.1.3` TokenPilot V3: Dart & GDScript Tree-sitter ASTs, 4-target bundled `.vsix` pipeline, `verifyAndInjectMcpRules` (2026-12-20)
- [x] `SP18.1.1..SP18.1.3` Chrono V3: `chrono-core` `wasm32`, Flutter Web WASM + IndexedDB, cross-platform local notifications (2026-12-20)
- [x] `SP19.1.1..SP19.1.3` Road Rush V3: hit-stop/springs/Doppler audio, DRS + `perf_profiler.gd`, SSIM visual regression suite (2026-12-20)
- [x] `SP20.1.1..SP20.2.2` New Game 1: *Aether Drift* (`apps/aether-drift/`) scaffolded, 60 Hz rhythm-grapple sim, shaders, synth audio, CI (2026-12-20)
- [x] `SP21.1.1..SP21.2.2` New Game 2: *Circuit Breaker: Neon Tactics* (`apps/circuit-breaker/`) scaffolded, 8×8 grid/BFS/intent AI, PCB diorama, undo stack, CI (2026-12-20)
- [x] `SP22.1.1..SP22.2.2` New Game 3: *Orbital Foundry* (`apps/orbital-foundry/`) scaffolded, Verlet gravity sim, 15 puzzles, blueprint codec, CI (2026-12-20)

## Games V4 — Polish & Playability Overhaul (`14/14`)
- [x] `S1-P1.1-SP1` Configure 4 game agent pods (`.agents/roster.json`), rules & live tracker `docs/PROJECT_STATUS_GAMES_V4.md` (2026-12-20)
- [x] `S2-P2.1-SP1..S2-P2.2-SP2` Circuit Breaker V4: crisp `layer=10` HUD, Reactor Node/BFS copper shader, Action Dock, procedural mech/drone rigs, Bezier intent arcs, knockback preview, onboarding & SSIM (2026-12-20)
- [x] `S3-P3.1-SP1..S3-P3.2-SP2` Orbital Foundry V4: clean HUD, blueprint modal, segmented Par gauges, Part Dock, draggable gizmos, 3-color trajectory arc, molten sparks, 3-Star Victory modal, `OF-01..05` & SSIM (2026-12-20)
- [x] `S4-P4.1-SP1..S4-P4.2-SP2` Aether Drift V4: Void Abyss plasma rail, Static Barrier Gates, Phase-Dash slice-through, BPM escalation, Run Summary retry, converging beat ring, Anchor #1 slow-mo onboarding, cyber-glider, MultiMesh lit-window city, camera lead/FOV & SSIM (2026-12-20)
- [x] `S5-P5.1-SP1` Cross-game QA gate (`48/48` GUT tests, `1,120` asserts, `p99 <= 0.489ms`, SSIM `>= 0.9994`, `pytest 17/17`, `secret_scan`=0, `0` isolation leaks) & Master CI green (`fc0b630`, `60/60`) (2026-12-20)
- [x] CI SSIM Gates Enabled: `enable_visual_ssim: true` across `ci-circuit-breaker.yml`, `ci-orbital-foundry.yml`, and `ci-aether-drift.yml` (2026-12-20)
