# Antigravity Multi-Agent Guide

## 1. Supported Antigravity Primitives Used
This repository uses verified Antigravity workspace mechanisms:
- **Always-on Root Rules:** [`AGENTS.md`](../AGENTS.md) (strictly `<24 KB` per Antigravity's per-file limit).
- **On-Demand Skills:** `.agents/skills/<skill-name>/SKILL.md` (progressive disclosure + `/<skill-name>` slash commands; replaces legacy `.agent/workflows/`).
- **Lifecycle Plugin & Hooks:** `.agents/plugins/appsuite-eng/` (`plugin.json`, `hooks.json`, `rules/AGENTS.md`, `scripts/safety_gate.py`).
- **Subagent Orchestration:** `define_subagent` + `invoke_subagent` (`Workspace: 'branch' | 'share' | 'inherit'`), `send_message`, and `run_workflow`.

## 2. Coordination Rules
1. **Single Writer Per File:** Never run two parallel write subagents against overlapping paths. Assign disjoint directories (e.g., `apps/chrono/` vs. `apps/tokenpilot/`).
2. **Workspace Isolation:** Writers run in `Workspace: 'branch'` (or `'share'`); read-only reviewers and researchers use `Workspace: 'inherit'` or `research`.
3. **Independent Review Gate:** Every feature or infrastructure phase requires an Independent Reviewer pass checking contract compliance, tests, dead controls, and security before Phase closeout.
4. **Course Correction:** Continuously compare progress against [`docs/PRODUCT_REQUIREMENTS.md`](PRODUCT_REQUIREMENTS.md), [`docs/TECHNICAL_ARCHITECTURE.md`](TECHNICAL_ARCHITECTURE.md), and the active subphase token ceiling.
