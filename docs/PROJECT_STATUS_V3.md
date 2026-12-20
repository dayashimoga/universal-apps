# Project Status Tracker — Universal Apps V3 & 3-Game Expansion

> **Baseline:** `universal-apps` (`main @ 413148d`)  
> **Requested Execution Order:** `Stage 16 → Stage 20 → Stage 21 → Stage 22 → Stage 17 → Stage 18 → Stage 19`  
> **Legend:** `[ ]` Pending · `[~]` In Progress · `[x]` Verified

| Order | Subphase ID | Stage / App | Title | Status | Budget (Tok) | Actual (Tok) | Est. Time | Verification Notes |
|---:|---|---|---|---:|---:|---:|---:|---|
| 1 | `SP16.1.1` | S16 Platform | Version Alignment & Ledger Deduplication | `[x]` | `8,000` | `5,600` | `25m` | `pytest` `17/17`, `validator.py` valid, `ledger_audit.py` (`48`→`46`, `2` dups, `500,700` tok), `secret_scan`=0 |
| 2 | `SP16.1.2` | S16 Platform | Antigravity Rules & Subphase Workflows | `[x]` | `9,000` | `4,200` | `30m` | `test_safety_gate.py` `5/5`, `secret_scan`=0, `AGENTS.md`==`.cursorrules` (`2774` chars) |
| 3 | `SP16.1.3` | S16 Platform | Reusable Godot CI & 30-Day Retention | `[x]` | `10,000` | `6,100` | `35m` | `_reusable-godot-game.yml` created, `ci-road-rush.yml` refactored, standalone `30d` retention, `pytest` `17/17`, `secret_scan`=0 |
| 4 | `SP20.1.1` | S20 Aether Drift | Scaffold & Register `aether-drift` | `[x]` | `8,000` | `5,200` | `25m` | Scaffolded, registered (`count: 4`), wired `ci-aether-drift`/`ci-master`/`release-apps`, `pytest` `17/17`, `secret_scan`=0 |
| 5 | `SP20.1.2` | S20 Aether Drift | 60 Hz Grapple Sim & Beat-Clock | `[x]` | `20,000` | `10,800` | `75m` | `gdlint` clean, GUT `3/3` suites (`7/7` tests, `168` asserts, `10k×3` seeds reachability + SHA-256 replay) |
| 6 | `SP20.2.1` | S20 Aether Drift | 2.5D Shaders & Micro-Details | `[x]` | `18,000` | `11,200` | `70m` | `gdlint` clean, GUT `4/4` (`9/9`, `184` asserts), `p99 <= 16.67ms`, `SSIM=1.0` across 3 GTX 1650 Ti PNGs |
| 7 | `SP20.2.2` | S20 Aether Drift | Diegetic HUD, Ghost Replay & CI | `[x]` | `14,000` | `8,900` | `50m` | `gdlint` clean, GUT `5/5` (`12/12`, `193` asserts), `export_presets.cfg` 5 OS, `secret_scan`=0 *(remote CI pending push)* |
| 8 | `SP21.1.1` | S21 Circuit Breaker | Scaffold & Register `circuit-breaker` | `[x]` | `8,000` | `4,600` | `25m` | Scaffolded, registered (`count: 5`), wired `ci-circuit-breaker`/`ci-master`/`release-apps`, `pytest` `17/17`, `secret_scan`=0 |
| 9 | `SP21.1.2` | S21 Circuit Breaker | 8×8 Grid, Power Graph & Intent AI | `[x]` | `20,000` | `10,200` | `75m` | `gdlint` clean, GUT `2/2` suites (`3/3` tests, `512` asserts, `500` seeded encounters) |
| 10 | `SP21.2.1` | S21 Circuit Breaker | Ortho 3D PCB Diorama & Micro-Details | `[x]` | `18,000` | `10,800` | `70m` | `gdlint` clean, GUT `3/3` (`4/4`, `520` asserts), `p99 <= 16.67ms`, `SSIM=1.0` on 2 GPU PNGs |
| 11 | `SP21.2.2` | S21 Circuit Breaker | Tactical HUD, Undo Stack & CI | `[x]` | `14,000` | `9,100` | `50m` | `gdlint` clean, GUT `4/4` (`7/7`, `533` asserts), `export_presets.cfg` 5 OS, `secret_scan`=0 *(remote CI pending push)* |
| 12 | `SP22.1.1` | S22 Orbital Foundry | Scaffold & Register `orbital-foundry` | `[x]` | `8,000` | `4,600` | `25m` | Scaffolded, registered (`count: 6`), wired `ci-orbital-foundry`/`ci-master`/`release-apps`/`standalone ci.yml`, `pytest` `17/17`, `secret_scan`=0 |
| 13 | `SP22.1.2` | S22 Orbital Foundry | Verlet Gravity Sim & Trajectory Predictor | `[x]` | `20,000` | `11,800` | `75m` | `gdlint` clean, GUT `2/2` (`5/5`, `82` asserts incl. 15/15 handcrafted + 4 endless sectors, symplectic energy <2%, 0 drift) |
| 14 | `SP22.2.1` | S22 Orbital Foundry | Deep-Space PBR, Lensing & Micro-Details | `[x]` | `18,000` | `11,600` | `70m` | `gdlint` clean, GUT `3/3` (`6/6`, `93` asserts), `SSIM` `1.0`/`0.9996` on GTX 1650 Ti, unit `p99 <= 16.67ms` (VSync capture `16.77ms`/`17.32ms`) |
| 15 | `SP22.2.2` | S22 Orbital Foundry | Blueprints, Par Metrics & CI | `[x]` | `14,000` | `9,200` | `50m` | `gdlint` clean, GUT `4/4` (`9/9`, `112` asserts), `export_presets.cfg` 5 OS, `secret_scan`=0 *(remote CI pending push)* |
| 16 | `SP17.1.1` | S17 TokenPilot | Dart & GDScript Tree-sitter Grammars | `[x]` | `18,000` | `13,400` | `60m` | `clippy` clean, `audit` 0 (`serde_json 1.0.157`), `38/38` tests, `llvm-cov` `91.87%` (`parser.rs` `91.30%`) |
| 17 | `SP17.1.2` | S17 TokenPilot | Platform-Bundled `.vsix` Packaging | `[x]` | `12,000` | `8,800` | `45m` | `pnpm audit` 0, `lint` clean, `vitest` `21/21`, `tokenpilot.vsix` (`78,380` B), `test_workflows.py` `4/4` *(remote 4-target matrix pending push)* |
| 18 | `SP17.1.3` | S17 TokenPilot | MCP Health Check & Rule Injector | `[x]` | `10,000` | `8,600` | `35m` | `pnpm lint` clean, `pnpm build` OK, `vitest` `24/24` (live `tp_health` <2s), Chrome E2E `E2E_ERRORS: []` |
| 19 | `SP18.1.1` | S18 Chrono | `chrono-core` `wasm32` Build | `[x]` | `16,000` | `10,800` | `55m` | `clippy` clean, `audit` 0 (`serde_json 1.0.157`), `llvm-cov` `92.23%`, `wasm-pack --target web` (`654,302` B), `test_workflows` `4/4` |
| 20 | `SP18.1.2` | S18 Chrono | Flutter Web WASM & IndexedDB | `[x]` | `18,000` | `12,400` | `65m` | `flutter analyze` 0, `11/11` tests (`91.98%` LCOV), `flutter build web --release` OK, Chrome E2E `window.chronoWasm` + `chrono_db` (`E2E_ERRORS: []`) |
| 21 | `SP18.1.3` | S18 Chrono | Background Local Notifications | `[x]` | `12,000` | `10,900` | `45m` | `flutter analyze` 0, `13/13` tests (`91.29%` LCOV, 0 overflows across `1440x900`/`800x600`/`390x844`), `flutter build web --release` OK |
| 22 | `SP19.1.1` | S19 Road Rush | Hit-Stop, Springs & Doppler Audio | `[x]` | `14,000` | `8,900` | `50m` | `gdlint` clean, GUT `9/9` suites (`31/31` tests, `300` asserts) |
| 23 | `SP19.1.2` | S19 Road Rush | DRS & Frame-Time Profiler | `[x]` | `12,000` | `9,200` | `45m` | `gdlint` clean, GUT `10/10` (`33/33`, `311` asserts), `--benchmark` `perf_report.json` `p99=0.316ms <= 16.67ms` (headless CPU sim/scene sync) |
| 24 | `SP19.1.3` | S19 Road Rush | SSIM Visual Regression Suite | `[x]` | `11,000` | `9,400` | `40m` | `gdlint` clean, `SSIM=1.0` across all 6 GTX 1650 Ti PNGs (`0` failed), wired `xvfb-run` + `enable_visual_ssim: true` in CI |
| **TOTAL** | **Stages 16→20→21→22→17→18→19** | **24 Subphases (3 Core Apps + 3 Games)** | **24/24** | — | **`330,000`** | **`216,300`** | **`19h 35m`** | — |
