# Test & Quality Gate Strategy

## 1. Mandatory Quality Gates
- **Pass Rate:** 100% of mandatory unit, integration, regression, and contract tests must pass after the final edit.
- **Coverage:** >90% meaningful line/branch coverage on core engines (`road-rush/src/sim`, `chrono/rust/chrono-core`, `tokenpilot/crates/tp-core`, `platform/`).
- **Zero Mocks as Production Proof:** Isolated unit tests may use fixtures/mocks, but release gates require real binary, UI, persistence, and integration verification.

## 2. Verification Layers by Product

| Layer | Road Rush | Chrono | TokenPilot | Platform Tooling |
|---|---|---|---|---|
| **Unit / Core** | GDScript GUT / headless `sim/` tests (solvability invariant, collision, scoring) | `cargo test` + independent reference date/TZ/ICS test vectors + `flutter test` | `cargo test` (Tree-sitter, FTS5, graph, tokenizer) + `vitest` (TS/Svelte) | `uv run pytest` (registry, scaffolder, publisher dry-run) |
| **Integration** | Replay determinism, save/load HMAC integrity, mission triggers | Rust-Flutter FFI/WASM bridge, SQLite persistence, ICS roundtrip | Extension <-> `tp-core` <-> MCP stdio <-> SQLite/Git diff invalidation | Subtree split/push simulation against local bare git remotes |
| **UI / E2E** | Frame pacing (60 FPS target), input responsiveness, screenshot visual check | Responsive breakpoints, 8 themes, keyboard/a11y, Chrome/desktop smoke | `@vscode/test-electron` + Svelte Webview controls & graph interaction | CLI smoke tests (`--help`, dry-run, exit codes) |
| **Security & Perf** | Static GDScript lint, save tampering test, 60 FPS soak test | `cargo audit`, TZ edge-case fuzzing, cold-start & scroll profiling | `cargo audit`, `pnpm audit`, zero-upload offline network guard | Secret scan, `actionlint`, permission audit |
