---
name: documentation-sync
description: Use when updating READMEs, CHANGELOG.md, TODO.md, PROJECT_STATUS.md, user/dev guides, or per-app documentation after code changes.
---

# Documentation Sync

1. Keep `CHANGELOG.md`, `TODO.md`, and `tooling/token_ledger.jsonl` strictly append-only—never overwrite or delete history.
2. Keep app-specific documentation inside `apps/<app>/docs/` so standalone subtree repositories remain self-contained.
3. Update `docs/REQUIREMENT_TRACEABILITY.md` and `docs/PROJECT_STATUS.md` in the same commit as completed deliverables.
4. Verify every local markdown link resolves on disk before committing.
