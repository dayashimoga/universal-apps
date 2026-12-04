# Universal Apps (`universal-apps`)

Canonical master monorepo and multi-agent engineering ecosystem housing three independent, production-grade applications with automated standalone GitHub repository publishing, independent CI/CD, versioning, security scanning, and release artifacts.

## Products

| Application | Path | Stack | Standalone Repo Target |
|---|---|---|---|
| **Road Rush** — Arcade Driving Game | `apps/road-rush/` | Godot 4 (GDScript), 2D/2.5D modular renderer | `road-rush` |
| **Chrono** — Calendar & Date Intelligence | `apps/chrono/` | Flutter, Rust core (FFI/WASM), SQLite, ICS | `chrono` |
| **TokenPilot** — AI Dev Efficiency Platform | `apps/tokenpilot/` | TypeScript (Antigravity/VS Code ext), Svelte Webview, Rust core (Tree-sitter, SQLite/FTS5), MCP, CLI | `tokenpilot` |

## Repository Layout

- `apps/` — Self-contained application codebases (zero cross-app runtime dependencies).
- `engineering/` — Global Engineering Contract, standards, security policies, release specs.
- `platform/` — Configuration-driven `app-registry`, `app-scaffolder`, `build-orchestrator`, `test-orchestrator`, and `repository-publisher`.
- `tooling/` — Shared developer utilities (telemetry, verification, environment diagnostics).
- `agents/` & `.agents/` — Antigravity rules, skills, subagent specifications, and lifecycle plugins.
- `.github/` — Master, per-app, and reusable CI/CD + standalone subtree publishing workflows.
- `docs/` — Master requirements, technical architecture, ADRs, platform matrix, traceability, and live project status.

## Documentation Map

- [Product Requirements](docs/PRODUCT_REQUIREMENTS.md)
- [Technical Architecture](docs/TECHNICAL_ARCHITECTURE.md)
- [Platform Compatibility](docs/PLATFORM_COMPATIBILITY.md)
- [Project Status](docs/PROJECT_STATUS.md)
- [Project Walkthrough & Gap Analysis](docs/PROJECT_WALKTHROUGH.md)
- [Changelog](CHANGELOG.md) | [Backlog (TODO)](TODO.md)

## Quick Start (Stage 0 Baseline)

```powershell
# Verify environment toolchains
git --version; rustc --version; flutter --version --suppress-analytics; node --version; uv --version
```

> Platform build/test orchestration and standalone publishing tooling are introduced sequentially across Stage 0 Phases 0.2–0.5.
