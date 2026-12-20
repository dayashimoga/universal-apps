# Workflow: Games V4 Subphase Execution Gate (`game-subphase-run`)

Binding checklist for executing **strictly one** V4 game polish subphase per turn across `apps/circuit-breaker/`, `apps/orbital-foundry/`, and `apps/aether-drift/`.

## 1. Pre-Flight Scope, Pod & Token Gate
1. Confirm the active subphase ID, `Max Budget (Tok)`, `Est. Time`, and acceptance criteria from `docs/PROJECT_STATUS_GAMES_V4.md`.
2. Verify pod ownership boundaries in `.agents/roster.json`:
   - **Game Designer / UX Architect:** `src/ui/`
   - **Gameplay / Physics Engineer:** `src/sim/`, `tests/unit/`
   - **VFX / Shader Specialist:** `src/render/`, `src/shaders/`, `src/audio/`
   - **QA / Perf Auditor:** `tests/visual/`, `perf_profiler.gd`
3. Before reading `>2` source files, invoke TokenPilot MCP (`tp_context_pack` with `budget <= 2500`, or `tp_impact` for refactors).
4. Mark the active subphase `[~]` in `docs/PROJECT_STATUS_GAMES_V4.md`.

## 2. Engineering Invariants & Budget Guard
1. **Vertical Isolation:** Zero cross-app imports, shared runtime packages, or shared lockfiles across `apps/*/`.
2. **Decoupled Sim:** Zero `Node3D` / `Control` imports inside `src/sim/`.
3. **Zero-Allocation Hot Paths:** Zero `new()`, array/dict allocations, or `load()` inside `_process()` / `_physics_process()`.
4. **Shader & HUD Isolation:** Post-processing (`tilt_shift_dof`, `speed_warp`) MUST run on a `SubViewport` or `CanvasLayer <= 0`, strictly beneath the HUD (`CanvasLayer >= 10`). Gate flash/shake/warp behind `reduced_flash` / `reduced_motion`.
5. **85% Budget Stop Rule:** Halt and report remaining work before exceeding `85%` of the subphase token ceiling.

## 3. Verification Gate
1. Run `gdlint src/ tests/` (`0` issues).
2. Run `godot --headless --path <app> --import` (when adding `class_name` scripts) and `godot --headless --path <app> -s addons/gut/gut_cmdln.gd -gexit` (`100%` pass).
3. When specified, verify `p99 <= 16.67ms` and `tooling/visual_ssim_check.py --threshold 0.97`.
4. Run `uv run --project platform python tooling/secret_scan.py --path <app>` (`0` findings).

## 4. Ledger Sync & Mandatory Halt
1. Update the subphase row in `docs/PROJECT_STATUS_GAMES_V4.md` to `[x]` with tokens used and raw verification notes.
2. Append **exactly one** JSONL row to `tooling/token_ledger.jsonl` (`subphase_id`, `status`, `budget_tokens`, `actual_tokens`, `timestamp_utc`, `measurement_mode`, `within_ceiling`, `notes`). Never mutate prior rows.
3. Report exact created/modified file paths, raw pass/fail metrics, token budget usage, and the next scheduled subphase.
4. **HALT** and wait for explicit user confirmation (`"Proceed"` / `"Approved"`).
