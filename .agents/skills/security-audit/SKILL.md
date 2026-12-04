---
name: security-audit
description: Use when reviewing diffs, dependencies, secrets, permissions, privacy guarantees, or CI workflows for security compliance.
---

# Security Audit

1. Verify compliance with `engineering/security/SECURITY.md`.
2. Scan diffs and configs for hardcoded secrets, tokens, private keys, or permissive `GITHUB_TOKEN` scopes.
3. Audit lockfiles and run ecosystem checks (`cargo audit`, `pnpm audit --prod`, `actionlint` / static checks).
4. Verify local-first privacy invariants: TokenPilot never uploads source without explicit authorization; Road Rush & Chrono run offline cleanly.
