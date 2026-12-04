# ADR-0001: Canonical Monorepo with Automated Standalone Subtree Publishing

- **Status:** Accepted
- **Date:** 2026-12-04
- **Stage / Phase:** Stage 0 / Phase 0.1 / Subphase 0.1.1

## Context
We must maintain three genuinely independent applications (`road-rush`, `chrono`, `tokenpilot`)—each with its own GitHub repository, lockfiles, CI/CD, releases, and issue tracking—while enforcing unified engineering standards, multi-agent workflows, and shared CI/scaffolding infrastructure from a single master repository (`universal-apps`).

## Decision
1. **Master Source of Truth:** All development lands in `universal-apps` under `apps/<app-id>/`.
2. **Strict Vertical Isolation:** Apps cannot depend on each other or on `platform/` at runtime. Each app contains its own manifest, lockfile, tests, and `docs/`.
3. **Config-Driven Registry:** `platform/app-registry/registry.json` declares all apps, standalone repo targets, platforms, and build/test entrypoints.
4. **Loop-Safe Subtree Publishing:** `platform/repository-publisher` splits `apps/<app-id>` via `git subtree` (or commit-filtered history sync) and pushes to the standalone repo only when `apps/<app-id>` tree SHA diverges from the remote's last `Source-Commit` marker. Standalone repos receive commits automatically and never push back to `universal-apps`.

## Consequences
- **Positive:** Preserves per-app commit history in standalone repos; prevents cross-app leakage and infinite CI loops; enables zero-restructure addition of future apps.
- **Negative:** Requires discipline never to commit directly to standalone mirrors (enforced via docs/CI guards) and requires `workflow` + `repo` GitHub token scopes for publisher automation.
