# Requirement Traceability Matrix

Every requirement traces `Requirement -> UI -> Implementation -> Persistence/Integration -> Tests -> Documentation -> Evidence`.

| Req ID | Product | Summary | Target UI | Target Implementation | Persistence / Integration | Target Tests | Target Docs | Status | Evidence |
|---|---|---|---|---|---|---|---|---|---|
| `RR-01` | Road Rush | Godot 4 2D/2.5D decoupled arch | Game viewport | `apps/road-rush/src/{sim,render}` | Scene tree + `RendererBridge` | Headless sim + launch smoke | `apps/road-rush/docs/` | `PENDING` | — |
| `RR-02` | Road Rush | Touch/swipe, keyboard, controller | Touch overlay + settings | `src/input/` | Input profile config | Input normalizer unit + UI | `apps/road-rush/docs/` | `PENDING` | — |
| `RR-03` | Road Rush | Physics, lane changes, collisions | HUD + vehicle visuals | `src/sim/physics.gd`, `collision.gd` | Deterministic state snapshot | Swept hitbox + kinematics tests | `apps/road-rush/docs/` | `PENDING` | — |
| `RR-04` | Road Rush | Procedural vehicles + fair traffic | Road entities | `src/sim/traffic_gen.gd` | Seeded PRNG | 10k-tick solvability invariant | `apps/road-rush/docs/` | `PENDING` | — |
| `RR-05` | Road Rush | Progressive difficulty & scoring | Score/combo/speed HUD | `src/sim/scoring.gd` | High-score persistence | Combo/near-miss/tier tests | `apps/road-rush/docs/` | `PENDING` | — |
| `RR-06` | Road Rush | Endless, levels, missions, trials, challenge | Mode select + HUD badges | `src/sim/modes/` | Mission/level progress | Per-mode state machine tests | `apps/road-rush/docs/` | `PENDING` | — |
| `RR-07` | Road Rush | Garage, unlockables, functional upgrades | Garage screen | `src/sim/garage.gd` | Encrypted/CRC save | Stat delta + unlock tests | `apps/road-rush/docs/` | `PENDING` | — |
| `RR-08` | Road Rush | Environments, weather, FX, audio, haptics | Shaders, particles, SFX | `src/render/`, `src/audio/` | Graphics/audio prefs | Quality preset + shader smoke | `apps/road-rush/docs/` | `PENDING` | — |
| `RR-09` | Road Rush | Near-miss cinematics, replay/ghost, offline | Replay HUD + leaderboard | `src/sim/replay.gd`, `src/persistence/` | Ghost binary + opt-in API | Replay determinism + offline test | `apps/road-rush/docs/` | `PENDING` | — |
| `RR-10` | Road Rush | Onboarding, a11y, graphics presets, 60 FPS | Onboarding + settings UI | `src/ui/` | User settings JSON | A11y + 60 FPS frame budget | `apps/road-rush/docs/` | `PENDING` | — |
| `CH-01` | Chrono | Flutter + Rust core + SQLite + ICS | App shell | `apps/chrono/{lib,rust/chrono-core}` | SQLite + FFI/WASM | `cargo test` + `flutter test` | `apps/chrono/docs/` | `PENDING` | — |
| `CH-02` | Chrono | Day/Week/Workweek/Month/Quarter/Year/Multi/Agenda/Timeline | Calendar workspace | `lib/features/views/` | Query cache | Widget + screenshot tests | `apps/chrono/docs/` | `PENDING` | — |
| `CH-03` | Chrono | Unlimited past/future nav, search, compare | Jump/search/compare bar | `lib/features/navigation/` | FTS/indexed queries | Extreme year + compare tests | `apps/chrono/docs/` | `PENDING` | — |
| `CH-04` | Chrono | Gregorian, ISO week, alt calendars | Calendar system selector | `rust/chrono-core/src/calendars/` | Locale settings | Cross-calendar conversion vectors | `apps/chrono/docs/` | `PENDING` | — |
| `CH-05` | Chrono | Events, recurrence, exceptions, tasks, notifications | Event/task drawers | `lib/features/events/`, `rust/rrule` | SQLite + OS notifications | RRULE/EXDATE + reminder tests | `apps/chrono/docs/` | `PENDING` | — |
| `CH-06` | Chrono | Calendar vs. elapsed-time arithmetic | Calculator mode toggle | `rust/chrono-core/src/arithmetic/` | Pure computation | DST transition vector tests | `apps/chrono/docs/` | `PENDING` | — |
| `CH-07` | Chrono | Diff, offsets, intervals, business/holidays | Calculators workspace | `rust/chrono-core/src/workdays/` | Holiday rule packs | Inclusive/exclusive + workday tests | `apps/chrono/docs/` | `PENDING` | — |
| `CH-08` | Chrono | Leap, Feb 29, month-end, DST, historical | Policy/TZ selectors | `rust/chrono-core/src/tz/` | IANA TZDB | Edge-case & fold/gap tests | `apps/chrono/docs/` | `PENDING` | — |
| `CH-09` | Chrono | Patterns, Friday 13th, specialized calcs, timelines | Intelligence & insights | `rust/chrono-core/src/patterns/` | Verified reference data | Pattern & calculator vector tests | `apps/chrono/docs/` | `PENDING` | — |
| `CH-10` | Chrono | TZ planner, ICS/JSON/CSV import/export, sync | Planner & backup UI | `rust/chrono-core/src/ics/` | File + optional CalDAV | ICS RFC 5545 roundtrip tests | `apps/chrono/docs/` | `PENDING` | — |
| `CH-11` | Chrono | 8 themes, custom fonts/layouts, widgets | Theme studio + widgets | `lib/theme/` | Theme prefs | Theme contrast & golden tests | `apps/chrono/docs/` | `PENDING` | — |
| `CH-12` | Chrono | Independent reference-vector validation | Diagnostic report view | `rust/chrono-core/tests/` | Reference JSON vectors | External reference test suite | `apps/chrono/docs/` | `PENDING` | — |
| `TP-01` | TokenPilot | TS/Svelte ext + Rust core + MCP + CLI | VS Code/AGY sidebar & webview | `apps/tokenpilot/{crates,packages}` | SQLite/FTS5 + optional vectors | `cargo test` + `pnpm test` | `apps/tokenpilot/docs/` | `PENDING` | — |
| `TP-02` | TokenPilot | Prompt capture & requirement extraction | Prompt Workbench | `crates/tp-core/src/prompt/` | Local audit DB | Extraction accuracy unit tests | `apps/tokenpilot/docs/` | `PENDING` | — |
| `TP-03` | TokenPilot | Compression modes, tokenizers, retention checks | Side-by-side diff editor | `crates/tp-core/src/compress/` | Audit history | Retention benchmark + fallback | `apps/tokenpilot/docs/` | `PENDING` | — |
| `TP-04` | TokenPilot | Knowledge graph + Git incremental indexing | Interactive graph Webview | `crates/tp-core/src/graph/` | SQLite + Git diff hook | AST + incremental invalidation | `apps/tokenpilot/docs/` | `PENDING` | — |
| `TP-05` | TokenPilot | Persistent version/freshness-aware memory | Memory inspector | `crates/tp-core/src/memory/` | SQLite/FTS5 | Freshness & staleness tests | `apps/tokenpilot/docs/` | `PENDING` | — |
| `TP-06` | TokenPilot | Task-aware context retrieval & dedup | Context Pack preview | `crates/tp-core/src/retrieval/` | Hybrid FTS5 + graph | Relevance & stale-guard tests | `apps/tokenpilot/docs/` | `PENDING` | — |
| `TP-07` | TokenPilot | Explain, impact, RCA, review, test-select, routing | Intelligence panels + MCP | `crates/tp-core/src/intel/` | MCP + CLI + local LLMs | Impact/RCA/routing tests | `apps/tokenpilot/docs/` | `PENDING` | — |
| `TP-08` | TokenPilot | Token/cost analytics, privacy & budget controls | Analytics dashboard | `packages/tp-webview/` | Local telemetry DB | Budget guard + upload-block test | `apps/tokenpilot/docs/` | `PENDING` | — |
| `TP-09` | TokenPilot | Documented APIs, zero paid cloud requirement | Extension settings | `packages/tp-extension/` | Local-only defaults | Offline + `@vscode/test-electron` | `apps/tokenpilot/docs/` | `PENDING` | — |
| `UX-01` | All Apps | Cohesive design systems, responsive, zero dead UI | All screens | Per-app UI layers | Theme/layout prefs | Screenshot + UI automation | Per-app UI specs | `PENDING` | — |
| `UX-02` | All Apps | A11y, keyboard nav, search, explicit states | All screens | Per-app UI layers | Local prefs | A11y audit + keyboard matrix | Per-app UI specs | `PENDING` | — |
| `PLT-01` | Platform | Config-driven `app-registry` & scaffolder | CLI | `platform/app-{registry,scaffolder}` | `registry.json` | Registry + dummy scaffold tests | `docs/DEVELOPMENT_GUIDE.md` | `VERIFIED` | `dummy-probe` roundtrip + 14/14 pytest |
| `PLT-02` | Platform | Loop-safe standalone subtree publishing | CI / CLI | `platform/repository-publisher` | Git remotes | Bare-repo subtree dry-run tests | `docs/BUILD_AND_RELEASE.md` | `IN_PROGRESS` | Bare-git verified; live CI dry-run green (needs `STANDALONE_PUBLISH_TOKEN` for auto-push) |
| `PLT-03` | Platform | Master/app CI, `workflow_dispatch`, releases | GitHub Actions UI | `.github/workflows/` | GitHub Releases | Workflow lint + CI run evidence | `docs/BUILD_AND_RELEASE.md` | `VERIFIED` | All 6 live GitHub Actions workflows green @ `a5cede2` |
| `PLT-04` | Platform | 100% pass, >90% coverage, security, runtime gates | CI reports | `platform/test-orchestrator` | Coverage/audit artifacts | Gate enforcement tests | `docs/TEST_STRATEGY.md` | `VERIFIED` | 14/14 pytest (91% cov), `secret_scan` ok, CI gate green |
