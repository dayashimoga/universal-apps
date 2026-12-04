---
name: token-efficient-dev
description: Use before and during every subphase to scope context, enforce token ceilings, prevent redundant reads, and log telemetry.
---

# Token-Efficient Development

1. Check `docs/PROJECT_STATUS.md` and current subphase complexity ceiling in `engineering/standards/TOKEN_EFFICIENCY_GUIDE.md`.
2. Locate targets via `rg -n` and read bounded line ranges (<150 lines) instead of full files; rely on `git diff` for recent edits.
3. Reserve ~15% of the subphase token budget for final tests, link/lint validation, and ledger updates.
4. Append an entry to `tooling/token_ledger.jsonl` distinguishing `estimated` vs. `measured` token usage; stop and ask approval if ceiling is insufficient.
