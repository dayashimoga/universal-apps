# Product Requirements Specification

Master requirement catalog for `universal-apps`. Every requirement ID maps to UI, implementation, persistence/integration, tests, and evidence in `REQUIREMENT_TRACEABILITY.md`.

---

## 1. Road Rush (`RR-*`) — Arcade Driving Game

| ID | Requirement | Priority |
|---|---|---|
| `RR-01` | Godot 4 (pure GDScript) 2D/2.5D top-down arcade obstruction-avoidance game architected cleanly (simulation decoupled from view) for future 3D expansion. | P0 |
| `RR-02` | Responsive multi-input controls: touch/swipe & dual on-screen touch zones, keyboard, and gamepad/controller with configurable sensitivity & deadzones. | P0 |
| `RR-03` | Smooth vehicle physics: continuous velocity/steering/lane-change interpolation, draft/boost mechanics, accurate hitbox/polygon collisions (no fake physics). | P0 |
| `RR-04` | Procedural vehicles (cars, trucks, buses, motorcycles) & road obstacles with **provably fair traffic generation** (always leaves >=1 passable corridor within vehicle width + reaction margin; zero impossible walls). | P0 |
| `RR-05` | Progressive difficulty scaling (speed tiers, density, lane/hazard patterns, boss/chase threats) and distance/survival/near-miss/combo scoring. | P0 |
| `RR-06` | Game modes: Endless, Levels, Missions (e.g., Dual Control, Boss Escape, Slalom), Time Trials, and Daily/Curated Challenge modes. | P0 |
| `RR-07` | Functional Vehicle Garage: unlockable vehicles, visual customization (neon liveries, trails, rims), and real stat upgrades (acceleration, handling, shield, boost, magnet) backed by verified telemetry. | P1 |
| `RR-08` | Dynamic environments & visual FX: neon synthwave/cyberpunk road themes, weather (rain/fog/storm), dynamic lighting/glow, particles, shadows, reflections, animations, synthesized/layered audio, and mobile/controller haptics. | P1 |
| `RR-09` | Cinematic near-miss slow-mo/camera punch, deterministic replay & ghost racer playback, full offline play, persistent encrypted/checksummed save state, and optional opt-in leaderboards (never blocking offline play). | P1 |
| `RR-10` | Interactive onboarding, settings, accessibility (colorblind palettes, reduced flash/shake, subtitles/visual cues, input remapping), and graphics-quality presets targeting stable 60 FPS. | P0 |

---

## 2. Chrono (`CH-*`) — Advanced Calendar & Date Intelligence

| ID | Requirement | Priority |
|---|---|---|
| `CH-01` | Flutter UI + Rust core engine (`chrono`/calendar-verified crate + custom validated arithmetic) + SQLite local persistence + RFC 5545 ICS interoperability. | P0 |
| `CH-02` | Full view suite: Day, Week, Workweek, Month, Quarter, Year, Multi-Year, Agenda, and Timeline views with instant navigation and search. | P0 |
| `CH-03` | Unlimited past/future date navigation, multi-date search, and side-by-side date/period comparisons. | P0 |
| `CH-04` | Calendar systems: Proleptic/Gregorian, ISO-8601 week numbering, regional first-day-of-week/weekend configs, and supported alternative calendars (e.g., Julian/historical cutover, Hijri/Islamic, Hebrew, Lunar/Solar reference conversions where mathematically specified). | P0 |
| `CH-05` | Full productivity suite: Events, RRULE recurrence + EXDATE/RDATE exceptions, reminders, tasks, deadlines, milestones, and local notifications. | P0 |
| `CH-06` | Strict separation of **calendar arithmetic** (years/months/days respecting month-end & leap rules) vs. **elapsed-time arithmetic** (exact SI/UTC/TAI seconds, hours, minutes across DST transitions). | P0 |
| `CH-07` | Calculators: date difference, forward/backward offsets, compound intervals, inclusive/exclusive bounds, business/working days with customizable weekends & regional holiday sets. | P0 |
| `CH-08` | Edge-case precision: leap years (4/100/400 rule), Feb 29 handling policies, month-end clamping/overflow modes, DST spring-forward/fall-back gaps & folds, IANA time zones, and historical Julian-to-Gregorian reform awareness. | P0 |
| `CH-09` | Date intelligence & pattern discovery: weekday patterns, nth weekday of month/year, Friday the 13th finder, matching yearly calendars, weekday distributions, age/birthday/anniversary/countdown/project-duration/fiscal/academic calculators, and verified historical/future timelines (no fabricated history). | P1 |
| `CH-10` | Multi-timezone world planner, ICS/JSON/CSV import & export, local backup/restore, shareable summaries, and optional real sync adapters (CalDAV/local file sync; zero fake sync). | P1 |
| `CH-11` | 8 curated themes (Aurora, Glass, Neon, Minimal, Nature, Pastel, Dark Pro, Classic) + custom colors, fonts, layouts, backgrounds, animations, desktop/mobile widgets, and data visualizations. | P1 |
| `CH-12` | Independent reference-vector validation suite verifying every date/TZ/ICS calculation against authoritative external test vectors. | P0 |

---

## 3. TokenPilot (`TP-*`) — AI Development Efficiency Platform

| ID | Requirement | Priority |
|---|---|---|
| `TP-01` | Local-first, privacy-conscious Antigravity/VS Code-compatible extension (TypeScript + Svelte Webview), Rust core (`tree-sitter`, SQLite/FTS5, optional local vector index), MCP server, and cross-platform CLI. | P0 |
| `TP-02` | **Prompt Intelligence:** Capture prompts via supported IDE UI/clipboard/CLI/MCP; extract objectives, requirements, constraints, decisions, and acceptance criteria. | P0 |
| `TP-03` | **Prompt Optimization:** Redundancy removal & compression across Conservative/Balanced/Aggressive modes with safe fallback, tokenizer-accurate token counts (actual model tokenizers), side-by-side diff editing, retention checks, warnings, approval gate, and audit log—never silently dropping mandatory requirements/exclusions/examples. | P0 |
| `TP-04` | **Project Knowledge Graph:** Tree-sitter AST indexing of files, symbols, functions, classes, APIs, dependencies, schemas, tests, configs, and docs; interactive Webview graph (search, filters, node/edge inspection); requirement-to-code-to-test traceability; Git-aware incremental re-indexing & stale-summary invalidation. | P0 |
| `TP-05` | **Persistent Project Memory:** Version-aware, source-traceable, freshness-checked store of architecture, decisions, contracts, file summaries, stage/phase/subphase status, bugs, verified fixes, test evidence, and limitations. | P0 |
| `TP-06` | **Context Optimization:** Task-aware retrieval combining exact-symbol, FTS5, dependency graph, and optional local semantic search; deduplication, generated-file exclusion, unchanged verified context reuse; strict rule never to trust stale summaries over live source. | P0 |
| `TP-07` | **Development Intelligence:** Code explanation/navigation, blast-radius change-impact analysis, root-cause bug investigation + verified issue memory, refactoring/security/code review, architecture-drift detection, focused test selection, regression analysis, doc-update proposals, task decomposition, prompt templates, and supported model/local-LLM/MCP/CLI routing. | P1 |
| `TP-08` | **Analytics & Privacy:** Track original vs. optimized tokens, context size, actual provider usage (when API reports it) vs. estimated savings (explicitly labeled), repeated context avoided, budget caps, local-only mode, and zero unauthorized source uploads. | P0 |
| `TP-09` | **Honest Integration:** Use only documented VS Code/Antigravity extension APIs, MCP protocol, authorized provider APIs, and clipboard/CLI fallback; local indexing and optimization require zero paid cloud services. | P0 |

---

## 4. Shared UI/UX & Platform Ecosystem (`UX-*`, `PLT-*`)

| ID | Requirement | Priority |
|---|---|---|
| `UX-01` | Premium, cohesive, non-generic visual design systems per app with responsive desktop/tablet/mobile layouts, light/dark & custom themes, animations, and zero dead/decorative-only controls. | P0 |
| `UX-02` | Keyboard navigation, screen-reader semantics, search, shortcuts, onboarding, contextual help, and explicit loading/empty/offline/error/success states. | P0 |
| `PLT-01` | Configuration-driven `app-registry` & `app-scaffolder` allowing new apps to be added without restructuring existing apps or workflows. | P0 |
| `PLT-02` | Reproducible subtree publishing from `universal-apps` to standalone GitHub repos (`road-rush`, `chrono`, `tokenpilot`) preserving history and preventing CI/publish loops. | P0 |
| `PLT-03` | Master & independent GitHub Actions workflows with path filtering, manual `workflow_dispatch` (`app`, `platforms`, `mode`, `version`), per-app/platform downloadable artifacts, checksums, manifests, test reports, and GitHub Releases. | P0 |
| `PLT-04` | Global quality gates: 100% mandatory test pass rate, >90% meaningful coverage on core/critical paths, security scans, and verified runtime/UI evidence. | P0 |
