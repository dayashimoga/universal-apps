# Technical Architecture

## 1. Monorepo & Standalone Repository Topology

`universal-apps` is the canonical source of truth. Each application under `apps/<app-id>/` is an **isolated vertical slice**:

```text
universal-apps (Master Monorepo)
 ├── apps/road-rush/    ──(git subtree split/push)──▶ github.com/<owner>/road-rush
 ├── apps/chrono/       ──(git subtree split/push)──▶ github.com/<owner>/chrono
 ├── apps/tokenpilot/   ──(git subtree split/push)──▶ github.com/<owner>/tokenpilot
 ├── platform/          ──(registry, scaffolding, build/test/publish orchestration)
 ├── engineering/       ──(contracts, standards, security, release policies)
 └── .agents/ & agents/ ──(Antigravity skills, rules, subagents, hooks)
```

### Isolation Rules
1. **Zero Cross-App Dependencies:** `apps/road-rush`, `apps/chrono`, and `apps/tokenpilot` never import code, assets, or packages from one another or from `platform/`.
2. **Independent Dependency Graphs:** Each app owns its own lockfiles (`Cargo.lock`, `pubspec.lock`, `pnpm-lock.yaml`, `project.godot`), configuration, test suites, docs, and semantic version (`VERSION` / manifest).
3. **Configuration-Driven Registry (`platform/app-registry/registry.json`):** Adding a 4th application only requires adding an entry in `registry.json` (or running `app-scaffolder`); CI path filters, build/test orchestrators, and standalone publishers read `registry.json` dynamically.
4. **Loop-Safe Subtree Publishing:** `repository-publisher` computes the tree SHA of `apps/<id>` against the standalone repo's recorded source trailer (`Source-Commit: <sha>`). It only pushes when `apps/<id>` actually changed, tagging commits with `[skip ci]` on mirror metadata syncs if needed and never pushing back into `universal-apps`.

---

## 2. Application Architectures

### 2.1 Road Rush (`apps/road-rush/`)
- **Engine:** Godot 4.3+ using pure **GDScript** (keeps builds portable across Linux/Windows/macOS/Android/iOS CI without .NET SDK coupling; verified against local environment).
- **Decoupled Core Pattern:**
  - `src/sim/` — Deterministic, frame-rate-independent fixed-timestep (`60 Hz` logic tick) simulation: lane graph, kinematic vehicle controller, swept-AABB/OBB collision detector, fair-corridor traffic generator (solvability invariant checker), scoring/combo/rage state machine, mission evaluator, and deterministic PRNG replay recorder. Fully testable headlessly via Godot CLI (`--headless`).
  - `src/render/` — Visual presentation layer consuming simulation state snapshots: modular 2D/2.5D perspective road shader, neon glow/bloom post-process (inspired by neon lane glow + cyberpunk rage + 2.5D hazard vistas), procedural vehicle vector/sprite layers, weather/particles, camera trauma/near-miss slow-mo. Designed behind a `RendererBridge` interface so a future 3D scene tree swaps in cleanly.
  - `src/audio/` & `src/input/` — Unified input normalizer (touch swipe, dual left/right zones, keyboard, controller) + dynamic audio mixer & haptic bridge.
  - `src/persistence/` — Versioned local JSON/binary save with HMAC/CRC integrity check, ghost runs, garage unlocks, settings, and optional opt-in leaderboard client interface.

### 2.2 Chrono (`apps/chrono/`)
- **Hybrid Architecture:** Flutter UI + Rust Date Intelligence Core + SQLite.
  - `rust/chrono-core/` — Pure Rust library exposing C-ABI / `flutter_rust_bridge` (plus `wasm32` target for Web) covering:
    - Calendar arithmetic vs. elapsed-time arithmetic engines (strict type separation: `CalendarDelta` vs. `ExactDuration`).
    - Proleptic Gregorian, ISO-8601 week numbering, Julian historical cutover, Hijri/Hebrew/lunar algorithms, IANA time-zone DB (`jiff`/`chrono-tz`), DST fold/gap resolution.
    - Working-day / holiday rules engine, pattern discovery (Friday 13th, matching calendars, nth weekdays), RRULE expansion, and RFC 5545 ICS parser/serializer.
  - `lib/` (Flutter) — Clean feature-first presentation & state layer: adaptive multi-breakpoint layouts (mobile/tablet/desktop/web), 8 theme tokens (`Aurora`, `Glass`, `Neon`, `Minimal`, `Nature`, `Pastel`, `Dark Pro`, `Classic`), SQLite storage (`drift`/`sqlite3` native + WASM worker for web), local notification scheduler, and optional CalDAV/file sync provider.

### 2.3 TokenPilot (`apps/tokenpilot/`)
- **Modular Local-First Architecture:**
  - `crates/tp-core/` (Rust) — High-speed repository walker (respecting `.gitignore` + generated-file rules), Tree-sitter multi-language parser (TS/JS, Rust, Python, Dart, GDScript, Markdown/JSON/YAML), dependency & call/import graph builder, SQLite + FTS5 persistent knowledge & memory store, Git diff/staleness invalidator, tokenizer counter (`tiktoken-rs` / model-specific tokenizers), and optional local embedding vector index.
  - `crates/tp-cli/` & `packages/tp-mcp/` — Cross-platform CLI binary (`tokenpilot`) and Model Context Protocol (MCP) stdio server exposing graph queries, traceability, context packs, memory read/write, and prompt optimization tools to Antigravity, VS Code, or local agents.
  - `packages/tp-extension/` & `packages/tp-webview/` — Documented VS Code / Antigravity extension host (commands, sidebar views, status bar token meter, clipboard/editor prompt workbench, Git hooks) + Svelte interactive Webview featuring side-by-side prompt optimizer, retention checker, analytics dashboard, and GitNexus-style interactive force-directed Knowledge Graph.

---

## 3. Visual & UX Architecture (All Apps)
- Each app ships a dedicated `design_tokens` spec (typography scale, semantic color tokens, spacing, motion curves, contrast ratios >= WCAG AA).
- All controls bind to real state transitions and pass UI automation + screenshot verification; no decorative-only buttons or stubbed views.
