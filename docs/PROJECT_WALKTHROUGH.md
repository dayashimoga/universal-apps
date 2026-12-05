# Universal Apps (`universal-apps`) — V2 Project Walkthrough & Production Verification

> **Monorepo `main` Verified App Tree Commit:** `c9737c2` (`https://github.com/dayashimoga/universal-apps`)  
> **Stage Status:** All planned V1 & V2 stages (**Stage 0 – Stage 15**, `46 / 46` subphases across `S0..S15`) `DONE`  
> **Requirements:** `44 / 44` (`RR-01..10`, `CH-01..12`, `TP-01..09`, `UX-01..02`, `PLT-01..04`) marked `VERIFIED` in [REQUIREMENT_TRACEABILITY.md](REQUIREMENT_TRACEABILITY.md)  
> **Audit Report:** [V2_AUDIT_REPORT.md](V2_AUDIT_REPORT.md)

---

## 1. Repository, Subtree Distribution & Live CI Topology

`universal-apps` houses three strictly independent applications under `apps/` plus shared platform tooling and GitHub Actions workflows, synchronized via history-preserving `git subtree split` into independent GitHub repositories:

| Application / Repo | Path | Standalone Repo | Subtree Tree / Split SHA | Monorepo CI Run (`conclusion`) | Standalone CI Run (`conclusion`) |
|---|---|---|---|---|---|
| **Universal Apps Monorepo** | `/` | `dayashimoga/universal-apps` | `c9737c2` (`main`) | `47487729906` Master (`success`), `47487729898` Platform (`success`) | N/A |
| **TokenPilot v2** | `apps/tokenpilot/` | `dayashimoga/tokenpilot` | `f640897b` / `46e13330` | `47489550656` (`success`, 6/6 jobs: Linux/Win/macOS/VSIX) | `47489580351` (`success`) |
| **Road Rush v2** | `apps/road-rush/` | `dayashimoga/road-rush` | `a6d76f7a` / `9a9bdf16` | `47482979510` (`success`, 7/7 jobs: Win/Linux/macOS/Android/iOS) | `47488522009` (`success`) |
| **Chrono v2** | `apps/chrono/` | `dayashimoga/chrono` | `97134151` / `cf127b6e` | `47487729927` (`success`, 8/8 jobs: Web/Win/Linux/macOS/Android/iOS) | `47488546345` (`success`) |

### Key Isolation & Publishing Invariants
- **Zero Cross-App Imports:** Static scan confirms zero cross-app dependencies or shared lockfiles across `apps/tokenpilot`, `apps/road-rush`, and `apps/chrono`.
- **Zero Secret Findings & Zero Advisories:** `tooling/secret_scan.py` returns `0` findings (`ok: true`); `cargo audit` (`164` TokenPilot crates, `40` Chrono crates) and `pnpm audit --prod` return `0` vulnerabilities.
- **Idempotent Loop-Safe Publishing (`PLT-02`):** Second-pass execution of `platform/repository-publisher/publisher.py --owner dayashimoga --execute` returned `"status": "skipped-unchanged"` across all 3 standalone remotes.

---

## 2. Stage 11 – Stage 15 (V2 Production Upgrade) Execution Summary

Full historical Stage 0–15 ledger lives in [PROJECT_STATUS.md](PROJECT_STATUS.md), [TODO.md](../TODO.md), and [token_ledger.jsonl](../tooling/token_ledger.jsonl).

- **Stage 11 — Foundation Hardening & Live CI Proof (`S11-P11.1-SP11.1.1..SP11.1.3`):**
  - Eliminated `RUSTSEC-2026-0459` (`rusqlite` `0.32 -> 0.43` / `libsqlite3-sys` `0.40`) and migrated Chrono timezone math from `chrono`/`chrono-tz` to `jiff` `1.1.0` (`ADR-0003`), achieving `cargo audit` `0` vulnerabilities/warnings.
  - Enforced `cargo audit`, `pnpm audit --prod`, `>90%` coverage (`llvm-cov` & Flutter LCOV), and `gdlint` gates in CI; added self-contained `.github/workflows/ci.yml` templates to all 3 standalone apps and `platform/app-scaffolder`.

- **Stage 12 — TokenPilot v2 (`S12-P12.1-SP12.1.1..SP12.2.3`):**
  - Built live `tokenpilot serve` HTTP/WebSocket daemon (`axum 0.8` + `tokio`) with dual-transport `bridge.ts`, debounced VS Code `FileSystemWatcher` (`watchCoordinator.ts`), worktree-safe CLI Git hook installer (`tokenpilot hooks install/status/uninstall`), and local n-gram TF-IDF SQLite vector index (`semantic.rs`, `96.73%` cov) achieving `>=45%` token reduction @ `100%` definition/test recall.
  - Built 60 FPS `KnowledgeGraphCanvas` (cluster halo glows, curved Bezier edges, minimap, pan/zoom/drag), collapsible Folder Explorer, `workspace.read_file` Slide-Over Syntax Inspector, Pre-Submit `PromptWorkbench` (multi-model gauges, LCS inline diff, lock chips, bundle export), graph-linked `IntelligencePanel`, opt-in Ollama/remote `provider.rs` bridge (`measured_provider` SQLite telemetry), `AnalyticsPanel` SVG bar/donut charts, and Playwright 6-tab E2E (`E2E_ERRORS: []`).
  - **Metrics:** `32/32` Rust tests (**91.97%** `cargo llvm-cov`), `17/17` Vitest (`7/7` files), `0` clippy/`tsc` warnings, packaged `tokenpilot.vsix`.

- **Stage 13 — Road Rush v2 (`S13-P13.1-SP13.1.1..SP13.2.3`):**
  - Built decoupled Godot 4.3 `Node3D` PBR pipeline (`RRRendererBridge3D` behind `RRRendererBridge`, ACES + Glow/Bloom + Fog, `wet_asphalt.gdshader`), `RRVehicleFactory3D` (7 multi-part 3D vehicles including spinning wheels, `SpotLight3D` headlights, brake flares, VTOL Boss Juggernaut), 3 dynamic 3D biomes (`RREnvironmentDirector3D`: Synthwave Canyon, Cyber Metropolis, Storm Overpass with `GPUParticles3D` rain/spray and `reduced_flash`-gated lightning), and `RRFxDirector3D` (spring roll/pitch, `ImmediateMesh` neon trails, `0.35x` near-miss slow-mo, sparks/shatter/debris).
  - Implemented 5-sector `Levels`, mirrored wingman `Dual Control` + quantum tether, `Neon Slalom` gates, `Boss Escape` laser reticle/plasma beams, Onboarding Tutorial, `StyleBoxFlat` neon arcade HUD + radial Speedometer, live 3D Turntable Garage, and continuous RPM synth audio (`sfx_engine.gd`).
  - **Metrics:** `gdlint` clean (`0` issues), `8/8` GUT suites (`28/28` tests, `283` assertions), GTX 1650 Ti GPU captures verified across Title, Garage, 3 Biomes, Dual/Slalom/Boss, and Gameplay (`GPU_EXIT=0`).

- **Stage 14 — Chrono v2 (`S14-P14.1-SP14.1.1..SP14.2.3`):**
  - Completed live UTF-8 `package:ffi` marshaling (`chrono_ffi_native.dart`), cross-platform persistent storage (`sqlite-ffi` + `json-file` fallback + `web-localstorage`), full RFC 5545 `RRULE`/`EXDATE`/`RDATE` parity (`ChronoRRuleEngine`), natural-language Quick-Add (`ChronoNlParser`), constrained rich `EventEditorSheet`, 6 Regional Holiday Packs (`US`/`IN`/`UK`/`EU`/`JP`/`ISO`), `ChronoReminderEngine` alert banner, `.ics`/`.json`/`.csv` `ChronoFileService`, and opt-in `CalDavSyncEngine` (`idle`/`connecting`/`success`/`offline`/`error`).
  - Upgraded all 8 curated themes (`Aurora`..`Classic`) to WCAG 2.1 AA (`>=4.5:1`) multi-stop atmospheric gradients with `BackdropFilter` `ChronoGlassPanel` and tabular numerals; rebuilt responsive 3-pane adaptive Calendar (`CalendarLeftSidebar`, zero-cutoff 6-row Month grid with multi-day spanning bars, Day/Week crimson `current-time-line`, `CalendarDayInspector` with `MoonPhasePainter` & multi-calendar badges); added `DstTimelineDiagramCard`, `WeekdayDistributionChart`, `ChronoMoonDialCard`, and interactive 24h `WorldTimezoneHeatmapCard` (`Golden Hour` overlap).
  - **Metrics:** Rust `7/7` tests (**92.23%** `cargo llvm-cov`), `cargo clippy -- -D warnings` clean, `flutter analyze` clean, `11/11` Flutter tests (**92.01%** Dart LCOV, `0` RenderFlex overflow across `1440x900`, `800x600`, `390x844`), `flutter build web --release` clean, headless Chrome E2E (`E2E_ERRORS: []`).

- **Stage 15 — Ecosystem Audit, Live CI Proof & Standalone Sync (`S15-P15.1-SP15.1.1..SP15.1.2`):**
  - Re-audited all security, isolation, coverage, and side-by-side visuals ([V2_AUDIT_REPORT.md](V2_AUDIT_REPORT.md)); boosted Rust & Dart LCOV headroom for Linux LLVM; fixed `libchrono_core.so` pre-test build in Chrono CI and standalone `pnpm run package` syntax in TokenPilot CI; verified all monorepo & standalone GitHub Actions pipelines 100% GREEN; published all 3 V2 subtrees and proved second-pass `skipped-unchanged` idempotency.

---

## 3. Resolution of V1 Gap Analysis Items

Every V1 P0, P1, and P2 gap recorded at Stage 10 has been resolved cleanly in V2:
1. **`RUSTSEC-2026-0459` & `chrono` advisories (V1 P0):** Patched (`rusqlite` `0.43`, `jiff` `1.1.0`); `cargo audit` returns `0` vulnerabilities across both Rust workspaces.
2. **CI security/coverage gates (V1 P0):** `cargo audit`, `pnpm audit --prod`, `>90%` coverage (`cargo llvm-cov` / Flutter LCOV), and `gdlint` are enforced across monorepo and standalone workflows and verified green on GitHub Actions.
3. **Chrono UTF-8 FFI, SQLite/Web persistence, RRULE & CalDAV/Notifications (V1 P1):** All live in V2 with pure-Dart Web parity and explicit offline/error handling.
4. **TokenPilot Live Daemon, Watchers, Semantic Vectors & Ollama Bridge (V1 P1):** Implemented via `tokenpilot serve`, `FileSystemWatcher`, `semantic.rs`, and `provider.rs`.
5. **Road Rush 3D Shaders, Sub-modes & GPU Captures (V1 P2):** Real `Node3D` PBR wet-asphalt/bloom renderer (`RRRendererBridge3D`) + 7 procedural 3D vehicles + 3 biomes + Dual Control/Slalom/Boss/Tutorial + GTX 1650 Ti GPU captures complete.
6. **UI E2E & Standalone Repo CI Workflows (V1 P1/P2):** Headless Chrome/Playwright E2E tests (`E2E_ERRORS: []`) and self-contained standalone `.github/workflows/ci.yml` suites are live and verified green across `dayashimoga/{tokenpilot,road-rush,chrono}`.
