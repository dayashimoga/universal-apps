# Universal Apps — Antigravity Workspace Rules

Binding rules for all agents operating inside `universal-apps` (`H:\appsuite`).

## 1. Non-Negotiable Engineering Contract
- Follow [`engineering/contracts/ENGINEERING_CONTRACT.md`](engineering/contracts/ENGINEERING_CONTRACT.md): no fake/placeholder implementations, no hardcoded sample data posing as computed output, no dead UI controls, no swallowed errors, no exposed secrets, and no unverified test/signing/platform claims.
- Every feature must trace `Requirement -> UI -> Implementation -> Persistence/Integration -> Tests -> Documentation -> Evidence` in [`docs/REQUIREMENT_TRACEABILITY.md`](docs/REQUIREMENT_TRACEABILITY.md).

## 2. Staged Execution & Approval Protocol
- Hierarchy: `STAGE -> PHASE -> SUBPHASE -> TASKS`.
- Execute **one subphase at a time**, validate all acceptance criteria, and emit the full Completion Report.
- Stop and obtain explicit user approval before entering the next **Phase** or raising a token ceiling.
- Check [`docs/PROJECT_STATUS.md`](docs/PROJECT_STATUS.md) before starting work and update [`TODO.md`](TODO.md), [`CHANGELOG.md`](CHANGELOG.md), and [`tooling/token_ledger.jsonl`](tooling/token_ledger.jsonl) append-only upon completion.

## 3. Monorepo Isolation & File Ownership
- `apps/road-rush/`, `apps/chrono/`, and `apps/tokenpilot/` are **strictly independent**. Zero cross-app imports, shared runtime packages, or shared lockfiles.
- Parallel subagents must use isolated workspaces (`Workspace: 'branch'` or `'share'` for writers; `'inherit'` for read-only reviewers/researchers) and respect file ownership boundaries in [`agents/ROSTER.md`](agents/ROSTER.md).

## 4. Token-Efficient Context Discipline
- Target only needed files using `rg -n` and bounded `read_file` ranges (<150 lines) per [`engineering/standards/TOKEN_EFFICIENCY_GUIDE.md`](engineering/standards/TOKEN_EFFICIENCY_GUIDE.md).
- Activate matching skills in `.agents/skills/` before executing specialized work.
- All Python scripts run via `uv run` (never global `pip`).

## 5. Verification Gates
- 100% of mandatory tests must pass after the final edit; >90% meaningful coverage on core engines.
- Never report a build, UI flow, or release artifact as verified without observed command/test/screenshot evidence.
