# Codebase Guide

Orientation map for developers and Antigravity agents entering `universal-apps`.

| Directory | Purpose | Ownership |
|---|---|---|
| `apps/road-rush/` | Godot 4 arcade driving game (`src/sim`, `src/render`, `src/input`, `src/audio`, `src/persistence`, `tests/`, `docs/`) | Road Rush Engineers |
| `apps/chrono/` | Flutter + Rust + SQLite calendar & date intelligence (`lib/`, `rust/chrono-core/`, `test/`, `docs/`) | Chrono + Rust Engineers |
| `apps/tokenpilot/` | Antigravity/VS Code AI efficiency platform (`crates/tp-core`, `crates/tp-cli`, `packages/tp-extension`, `packages/tp-webview`, `packages/tp-mcp`, `docs/`) | TokenPilot + Rust Engineers |
| `engineering/` | Binding contracts, standards, token-efficiency guide, security, and release policies | Principal Architect / Security / Release |
| `platform/` | Config-driven registry, app scaffolder, build/test orchestrators, and standalone repo publisher | Platform / DevOps Engineers |
| `tooling/` | Token ledger (`token_ledger.jsonl`) and shared repo maintenance scripts | Platform / QA |
| `agents/` & `.agents/` | Subagent role specifications, Antigravity rules, skills, and engineering plugin | Principal Architect |
| `.github/` | Master, per-app, reusable, and subtree publishing workflows + templates | DevOps / Release Engineer |
| `docs/` | Master requirements, architecture, ADRs, compatibility matrix, test strategy, traceability, and status | Documentation / Architect |
