# ADR-0002: Per-Product Technology Stack Selection

- **Status:** Accepted
- **Date:** 2026-12-04
- **Stage / Phase:** Stage 0 / Phase 0.1 / Subphase 0.1.1

## Context
Each product has distinct performance, cross-platform, and offline requirements, verified against the audited local host (`Windows 11`, `rustc 1.99.1`, `Flutter 3.38.4`, `Node 25.8.2`, `uv 0.9.5`, no `.NET SDK`, no local Godot binary).

## Decisions
1. **Road Rush (`apps/road-rush`):** Godot 4.3+ with **pure GDScript** (decoupled `src/sim/` + `src/render/`). Skipping optional C# avoids `.NET SDK` coupling across desktop/mobile/Web/CI export templates while preserving clean modularity for future 3D expansion.
2. **Chrono (`apps/chrono`):** **Flutter** UI + **Rust** (`chrono-core` via FFI/`flutter_rust_bridge` and `wasm32`) + **SQLite**. Placing all calendar, elapsed-time, TZ/DST, recurrence, and ICS logic in Rust guarantees single-source precision validated by `cargo test` and reference vectors across every platform.
3. **TokenPilot (`apps/tokenpilot`):** **Rust** core (`tp-core` with `tree-sitter`, SQLite/FTS5, tokenizer engine) + **TypeScript** Antigravity/VS Code extension + **Svelte** Webview + **MCP** stdio server + native **CLI**. Native Rust indexing keeps AST/FTS5 indexing sub-second and 100% local without paid cloud dependencies.
4. **Platform Tooling (`platform/`, `tooling/`):** **Python 3.12+ managed via `uv`** for cross-platform registry validation, scaffolding, and orchestrator scripts.

## Consequences
- **Positive:** Every core logic engine (`sim/`, `chrono-core`, `tp-core`) runs headlessly and fast in CI and locally without heavy GUI overhead.
- **Constraints Noted:** Local Godot CLI installation is required before Stage 4 local runtime checks; local Flutter Android/Windows native builds require `ANDROID_HOME` / VS C++ workload or rely on CI runners (Web + Dart tests work locally immediately).
