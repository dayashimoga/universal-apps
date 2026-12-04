# Security Policy

## 1. Secret & Credential Hygiene
- Zero plaintext secrets, API keys, OAuth tokens, keystores, or `.mobileprovision` files committed to Git.
- Pre-commit / CI secret scanning inspects all diffs before merge or standalone subtree publish.
- GitHub Actions uses least-privilege `permissions:` per job (`contents: read` default; `contents: write` scoped strictly to release/publish jobs).

## 2. Supply Chain & Dependency Policy
- Every app pins dependencies via its own lockfile (`Cargo.lock`, `pubspec.lock`, `pnpm-lock.yaml`).
- Python tooling runs exclusively inside `uv`-managed environments (never global `pip`).
- Automated CI security checks per ecosystem:
  - Rust: `cargo audit` / `cargo deny` (or advisory DB check)
  - Node/TS: `pnpm audit --prod`
  - Flutter/Dart: `dart pub outdated` / dependency lock verification
  - Workflows/Scripts: pinned action versions/SHAs where supported and `actionlint` / shell lint checks.

## 3. Privacy & Local-First Guarantees
- **Road Rush:** Offline-first; optional leaderboards strictly opt-in with zero device fingerprinting.
- **Chrono:** All calendar/event/task SQLite data remains local unless user configures explicit export or sync.
- **TokenPilot:** Indexing, AST graph, FTS5, and basic prompt optimization run 100% locally. Never upload repository source to external services without explicit user authorization and visible privacy indicator.

## 4. Vulnerability Reporting
Report suspected security flaws via private security advisory or repository issue tagged `security` without disclosing exploit secrets publicly.
