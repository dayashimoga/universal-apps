# Engineering Standards

## 1. Git & Branching Conventions
- **Default Branch:** `main` (always releasable; Stage/Phase/Subphase commits reference IDs).
- **Commit Format:** Conventional Commits with Subphase tag:
  `feat(chrono): implement calendar vs elapsed arithmetic (S7-P7.3-SP7.3.1)`
  Types: `feat`, `fix`, `docs`, `chore`, `refactor`, `test`, `ci`, `sec`, `perf`.
- **Isolation:** Multi-agent edits use separate branches/worktrees with explicit file ownership; merge only after independent review & tests.

## 2. Code Quality Standards
- Small, single-purpose functions; shallow nesting; early returns.
- Zero duplicated logic across modules; parameterize variants via tables/mappings.
- Concise docstrings on public types/functions; comments explain *why*, never *what*.
- Per-app independence: zero cross-app imports (`apps/<x>` never references `apps/<y>` or `platform/`).

## 3. UI/UX Standards (All Applications)
- Distinctive design tokens per app (typography, palette, spacing, motion, WCAG AA contrast >= 4.5:1).
- Responsive breakpoints covering desktop, tablet, and mobile/compact layouts.
- Full keyboard navigation, focus rings, screen-reader labels, search, shortcuts, and onboarding.
- Explicit **Loading**, **Empty**, **Offline**, **Error**, and **Success** states—verified via screenshots and automated UI checks.

## 4. Documentation Integrity
- `CHANGELOG.md`, `TODO.md`, and `tooling/token_ledger.jsonl` are strictly **append-only**.
- App-specific docs live inside `apps/<app>/docs/`; shared cross-repo policies live in root `docs/` and `engineering/`.
