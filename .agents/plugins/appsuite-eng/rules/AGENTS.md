# Universal Apps Engineering Plugin Rules

## 1. Safety & Supply-Chain Discipline
- Never run destructive git resets/force-pushes or global `pip install` inside `universal-apps`; use `uv run`.
- Never commit secrets, keystores, `.env` files, or `.mobileprovision` credentials.
- Validate affected app tests before reporting any subphase complete.
- Never introduce cross-app imports, shared runtime packages, or shared lockfiles across `apps/*/`.

## 2. Token-First Retrieval (`tp_context_pack`-First)
- Before reading `>2` source files in any subphase, call TokenPilot MCP (`tp_context_pack` with `token_budget <= 2500`, or `tp_impact` before refactors).
- Prefer AST symbol spans and bounded line ranges (`<150` lines) over full-file dumps.
- Never emit `TODO`, `unimplemented!()`, hardcoded mock data posing as computed output, dead UI controls, or swallowed exceptions.

## 3. Typed Error Handling
- **Rust (`tp-core`, `tp-cli`, `chrono-core`):** Model domain errors explicitly with `thiserror`; return `Result<T, E>` across module boundaries and avoid `.unwrap()`/`.expect()` on untrusted runtime inputs.
- **TypeScript (`tp-extension`, `tp-webview`, `tp-mcp`):** Return discriminated `Result<T, E>` objects or typed JSON-RPC error payloads; never silently catch and drop errors.
- **Dart (`apps/chrono`):** Use typed `Result<T, E>` / sealed result states (`idle`/`connecting`/`success`/`offline`/`error`) across FFI, storage, file I/O, and network adapters.
- **GDScript (`apps/road-rush`, `apps/aether-drift`, `apps/circuit-breaker`, `apps/orbital-foundry`):** Validate invariants explicitly and return structured result dictionaries with explicit `ok`/`error` keys.

## 4. Versioned JSON-RPC 2.0 FFI / IPC Boundaries
- All cross-process and cross-language boundaries (stdio RPC, `axum` HTTP/WS daemon, stdio MCP, C-ABI UTF-8 `chrono_dispatch_json`, and `wasm-bindgen` `chrono_dispatch_json_wasm`) must exchange versioned **JSON-RPC 2.0** envelopes (`"jsonrpc": "2.0"`, typed `id`, `method`, `params` / `result` / `error`).
- Validate and allowlist methods at every host boundary (`WebviewMessageRouter`, MCP `TOOL_TO_RPC`, Rust dispatchers).
- Keep memory ownership explicit across C-ABI FFI (`chrono_free_string` paired with every allocated return pointer).

## 5. Games V4 Architecture, Pod Ownership & Rendering Contracts
- **4 Game Pods (`.agents/roster.json`):**
  - **Game Designer / UX Architect:** `apps/*/src/ui/`
  - **Gameplay / Physics Engineer:** `apps/*/src/sim/`, `apps/*/tests/unit/`
  - **VFX / Shader Specialist:** `apps/*/src/render/`, `apps/*/src/shaders/`, `apps/*/src/audio/`
  - **QA / Perf Auditor:** `apps/*/tests/visual/`, `apps/*/src/render/perf_profiler.gd`
- **Decoupled Simulation:** `src/sim/` owns rules, physics, timers, scoring, and win/loss invariants with zero `Node3D`/`Control` imports. `src/render/` and `src/ui/` are pure state observers.
- **Zero-Allocation Hot Paths:** Zero `new()`, array/dict allocations, or `load()` calls inside `_process()` or `_physics_process()`. Pre-allocate object pools and `ImmediateMesh` vertex buffers.
- **Shader & HUD Isolation:** Post-processing shaders (`tilt_shift_dof`, `speed_warp`) MUST run on a `SubViewport` or `CanvasLayer` layer `<= 0`, strictly beneath the HUD (`CanvasLayer` layer `>= 10`). All flash/shake/warp effects MUST respect `reduced_flash` and `reduced_motion`.

## 6. Performance & Visual Quality Budgets
- **Rust CLI startup/simple query latency:** `< 50ms`
- **Flutter UI frame build/raster time:** `< 8ms` (120 Hz headroom)
- **Godot 4.3 frame pacing:** `p99 <= 16.67ms` (60 FPS locked; trigger DRS when `p95 > 15.0ms`)
- **Visual regression gate (Godot):** `SSIM >= 0.97` against golden `1280x720` baselines
- **Coverage & security gates:** `>= 90%` line coverage on core engines, `0` `cargo audit` / `pnpm audit --prod` advisories, `0` `secret_scan.py` findings.
