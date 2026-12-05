# Universal Apps — Visual & Production-Readiness Audit + V2 Staged Upgrade Plan

> **Audit Basis:** Direct inspection of live local previews (`127.0.0.1:4173`, `127.0.0.1:4174`, Godot 4.3 GTX 1650 Ti GPU captures), [PROJECT_WALKTHROUGH.md](PROJECT_WALKTHROUGH.md), live `cargo audit` / `pnpm audit`, and GitHub Actions logs (`78cf92b` / `da04c55`).  
> **Execution Protocol:** Strict `STAGE -> PHASE -> SUBPHASE -> TASKS`. Execute **one subphase at a time**, validate acceptance criteria & live visual/test evidence, update [TODO.md](../TODO.md), [PROJECT_STATUS.md](PROJECT_STATUS.md), and [CHANGELOG.md](../CHANGELOG.md), and **wait for explicit user approval before entering the next Phase**.

---

## Part 1: Visual, Functional & Production-Readiness Audit (V1 Baseline)

The Stage 0–10 baseline proved the underlying algorithms, tests, and monorepo/standalone plumbing work, **but visually and experientially all three apps launched as functional prototypes rather than polished, production-grade products.**

### 1. TokenPilot — Gaps & Flaws
- **Visual & Standalone UX Flaw:** Opening TokenPilot standalone shows an empty black canvas (`0 nodes · 0 edges`, `"Standalone Webview Preview"`) because there is no local HTTP/WebSocket daemon bridging the browser UI to `tp-core`. The left Explorer header clips at narrow widths (`xplorer (0)`), and the SVG graph uses a static layout rather than an interactive force-directed topology.
- **Core Token-Saving Workflow Gaps:**
  - Missing automatic workspace indexing (`FileSystemWatcher` + optional Git `post-commit`/`post-checkout` hooks in `extension.ts`).
  - Missing local semantic similarity / embedding layer alongside FTS5 + AST graph (`TP-01`/`TP-06`).
  - Missing one-click **"Optimize Prompt + Minimal Repo Context Bundle"** pre-submit pipeline with inline diff highlighting, multi-model cost/token meters, and visual blast-radius node highlighting on the graph during code review/refactoring.
  - Missing opt-in HTTP adapter for local Ollama / authorized provider APIs to capture genuine **measured** provider tokens.

### 2. Road Rush — Gaps & Flaws
- **Visual, Material & Realism Flaw:** Cars render as flat colored rectangles (`draw_rect`) with two straight lines for trails; the road is a flat polygon with thin magenta lines; scenery consists of vertical cyan rectangles; UI buttons use default unstyled gray Godot panels.
- **Missing Animation, Juice & Realism:**
  - Missing sculpted multi-mesh 3D vehicle assemblies, rotating wheels, tinted glass cabins, headlight cones, brake-light flares, PBR wet asphalt texture, curbs, metallic guardrails, skyline buildings, tunnels, and HDR bloom post-processing.
  - Missing curved drift/boost light ribbons, spring suspension/body roll, guardrail sparks, near-miss cinematic slow-motion, speed lines, and dynamic RPM engine sound.
  - Missing distinct `Dual Control` mirror-drone gameplay, `Slalom` illuminated gates, multi-sector `Levels` campaign, and a 3D rotating Garage showcase.

### 3. Chrono — Gaps & Flaws
- **Visual & Layout Flaws:** Flat dark Material boxes, cramped single-line toolbar, clipped bottom Month week row (`21..27`, `28..30`), single-pane layout lacking mini-month sidebar & day inspector, missing color-coded multi-day event spanning bars, and thin visual contrast across the 8 themes.
- **Runtime & Production Persistence Flaws:**
  - `ChronoNativeBridge.evalJsonIfAvailable` in `apps/chrono/lib/core/chrono_ffi_native.dart` returns `null` (UTF-8 FFI marshaling unfinished).
  - Flutter's `ChronoRepository` stores events in RAM (`List<ChronoEntry>`) instead of persisting in Rust's `rusqlite` `ChronoStore` / web storage.
  - Missing natural-language quick-add, rich event editor (`RRULE` builder, visual `EXDATE`, reminders, category calendars), regional holiday packs, visual 24h TZ overlap heatmap, and interactive Moon/DST diagrams.

### 4. Cross-Cutting Security & CI Production-Readiness Flaws
- **`P0` CVE (`RUSTSEC-2026-0459`):** `cargo audit` fails (`exit=1`) on both TokenPilot and Chrono due to `libsqlite3-sys v0.30.1` (`rusqlite v0.32.1`, CVE-2026-119375, CVSS `6.8`; requires `>=0.39.0`).
- **Unmaintained Crate Warnings:** Chrono uses `chrono 0.4.45` (`RUSTSEC-2026-0543`) and `chrono-tz 0.10.4` (`RUSTSEC-2026-0555`).
- **CI Gates Missing:** `ci-tokenpilot.yml` and `ci-chrono.yml` do not enforce `cargo audit` or `llvm-cov >= 90%`; standalone mirrors lack their own `.github/workflows/`.

---

## Part 2: V2 Master Technical Roadmap (Stages 11–15)

| Stage | Theme | Phases | Subphases | Status |
|---|---|---:|---:|---|
| **Stage 11** | Security, Supply Chain & CI Hardening | 1 | 3 | `DONE` |
| **Stage 12** | TokenPilot v2 — Live Server, GitNexus Graph & End-to-End Token Saver | 2 | 6 | `NEXT (Awaiting Phase 12.1 Approval)` |
| **Stage 13** | Road Rush v2 — Realistic 3D/Shaders, Sculpted Cars, Environments & Juice | 2 | 6 | `PENDING` |
| **Stage 14** | Chrono v2 — Luxury 8-Theme UI, 3-Pane Calendar, Real Persistence & FFI | 2 | 6 | `PENDING` |
| **Stage 15** | V2 Ecosystem Visual Audit, Multi-Platform CI Proof & Standalone Sync | 1 | 2 | `PENDING` |

See [TODO.md](../TODO.md) and [PROJECT_STATUS.md](PROJECT_STATUS.md) for live subphase tracking and gates.
