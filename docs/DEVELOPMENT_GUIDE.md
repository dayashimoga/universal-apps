# Development Guide

## 1. Prerequisites
- **Git** (`2.40+`)
- **Rust** (`rustc`/`cargo` via `rustup`, including `wasm32-unknown-unknown` for Chrono web)
- **Node.js** (`22+`) & **pnpm** (`10+`)
- **Flutter** (`3.38+`) & **Dart** (`3.10+`)
- **uv** (`0.9+`) for Python platform tooling (`uv run ...`)
- **Godot 4.3+** CLI (for local Road Rush runs/tests; CI installs pinned Godot export templates)

## 2. Workspace Rules
- Work strictly inside `H:\appsuite` (never write project files outside workspace).
- Never cross-import between `apps/road-rush`, `apps/chrono`, and `apps/tokenpilot`.
- Follow Conventional Commits with Subphase IDs (`type(scope): summary (S#-P#.#-SP#.#.#)`).
- Consult [`engineering/contracts/ENGINEERING_CONTRACT.md`](../engineering/contracts/ENGINEERING_CONTRACT.md) and [`engineering/standards/TOKEN_EFFICIENCY_GUIDE.md`](../engineering/standards/TOKEN_EFFICIENCY_GUIDE.md) before every subphase.

## 3. Environment Setup & Recovery
- Clean caches safely without touching source: remove `target/`, `build/`, `.dart_tool/`, `node_modules/` inside individual app directories only.
- If using Podman on Windows for Linux container testing, keep container storage under `30 GB` (`podman system df` / `podman system prune`).
