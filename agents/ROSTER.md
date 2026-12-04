# Specialized Agent Roster

Machine-readable definitions live in [`agents/roster.json`](roster.json). Subagents are defined on-demand via Antigravity `define_subagent` using these contracts.

| Role ID | Title | Write Access | Default Workspace | Owned Scope | Primary Skills |
|---|---|---|---|---|---|
| `principal-architect` | Principal Architect & Product Analyst | Docs/Contracts | `inherit` | `docs/`, `engineering/`, `AGENTS.md` | `requirements-engineering`, `architecture-design`, `token-efficient-dev` |
| `ui-ux-designer` | UI/UX Design & Accessibility Lead | App UI/Specs | `branch` | `apps/*/docs/UI_*`, design tokens | `ui-ux-design` |
| `road-rush-engineer` | Road Rush Godot Engineer | Yes | `branch` | `apps/road-rush/` | `app-implementation`, `performance-engineering` |
| `chrono-engineer` | Chrono Flutter & Integration Engineer | Yes | `branch` | `apps/chrono/lib/`, `apps/chrono/test/` | `app-implementation`, `ui-ux-design` |
| `tokenpilot-engineer` | TokenPilot Extension & Svelte Engineer | Yes | `branch` | `apps/tokenpilot/packages/` | `app-implementation`, `ui-ux-design` |
| `rust-core-engineer` | Rust Core & Engine Engineer | Yes | `branch` | `apps/chrono/rust/`, `apps/tokenpilot/crates/` | `app-implementation`, `performance-engineering` |
| `platform-engineer` | Platform Registry & Tooling Engineer | Yes | `branch` | `platform/`, `tooling/` | `architecture-design`, `token-efficient-dev` |
| `qa-engineer` | QA & Test Automation Engineer | Tests Only | `branch` | `**/tests/`, `**/test/`, `docs/TEST_STRATEGY.md` | `testing-qa` |
| `security-engineer` | Application & Supply-Chain Security | Audits/Policies | `inherit` | `engineering/security/` | `security-audit` |
| `performance-engineer` | Performance & Profiling Engineer | Benchmarks | `branch` | Perf suites & budgets | `performance-engineering` |
| `devops-release` | DevOps & Release Engineer | Yes | `branch` | `.github/`, `engineering/release/`, `platform/repository-publisher/` | `github-actions-ci`, `release-engineering` |
| `docs-agent` | Technical Documentation Agent | Docs Only | `branch` | `**/docs/`, `README.md`, `CHANGELOG.md`, `TODO.md` | `documentation-sync` |
| `independent-reviewer` | Independent Code & Gate Reviewer | **Read-Only** | `inherit` | Reviews diffs, tests, traceability & DoD | `testing-qa`, `security-audit`, `token-efficient-dev` |
