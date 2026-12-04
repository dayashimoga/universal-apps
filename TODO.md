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
