# Workflow: Subphase Execution Gate (`subphase-execute`)

Binding checklist for executing **strictly one** V3 subphase per turn inside `universal-apps`.

## 1. Pre-Flight Scope & Token Gate
1. Confirm the active subphase ID, `Max Token Budget`, `Est. Time`, and acceptance criteria from `docs/PROJECT_STATUS_V3.md`.
2. Verify vertical isolation: all runtime edits stay strictly within the target app (`apps/<id>/`) or `platform/` / `.github/` / `.agents/` as specified.
3. Before reading `>2` source files, query TokenPilot MCP (`tp_context_pack` with `token_budget <= 2500`, or `tp_impact` for refactors).
4. Mark the active subphase `[~]` in `docs/PROJECT_STATUS_V3.md`.

## 2. Implementation & Budget Guard
1. Implement strictly what the subphase specifies — zero `TODO`, `unimplemented!()`, hardcoded sample output, swallowed errors, or dead UI controls.
2. Respect typed error handling (`thiserror`, `Result<T, E>`), versioned JSON-RPC 2.0 FFI/IPC boundaries, and performance budgets (`Rust CLI < 50ms`, `Flutter < 8ms`, `Godot p99 <= 16.67ms`, `SSIM >= 0.97`).
3. **85% Budget Stop Rule:** If estimated token usage hits `85%` of the subphase ceiling before completion, **STOP**, report remaining tasks, and request explicit user approval before continuing.

## 3. Verification Gate
1. Run every command listed under the subphase's **Verification Gate** after the final edit.
2. Fix any failures without bypassing checks, disabling linters, or lowering coverage gates (`>= 90%`).
3. Run `uv run --project platform python tooling/secret_scan.py` whenever workflows, configs, scripts, or credentials-adjacent code change.

## 4. Ledger Sync & Mandatory Halt
1. Update the subphase row in `docs/PROJECT_STATUS_V3.md` to `[x]` with measured actual/estimated tokens and raw verification notes; increment total completed count.
2. Append **exactly one** JSONL row to `tooling/token_ledger.jsonl` (`subphase_id`, `status`, `budget_tokens`, `actual_tokens`, `timestamp_utc`, `measurement_mode`, `within_ceiling`, `notes`). Never edit or delete prior lines.
3. Emit a concise completion report listing:
   - Exact created/modified file paths
   - Raw Verification Gate pass/fail metrics
   - Budget consumption (`actual / budget`)
   - Next scheduled subphase ID, title, and budget
4. **HALT** and wait for explicit user approval (`"Proceed"` / `"Approved"`) before starting the next subphase.
