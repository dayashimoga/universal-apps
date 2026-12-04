# Token-Efficient Development Guide

Goal: Minimize unnecessary AI input/output tokens, repeated file reads, and context rediscovery while preserving 100% correctness, testing, security, and documentation quality.

## 1. Subphase Complexity Ceilings (Input + Output Tokens)

| Complexity | Ceiling | Typical Scope |
|---|---:|---|
| `XS` | 2,000 | Single config/doc tweak or targeted bugfix |
| `S` | 4,000 | Small isolated module, template, or script + tests |
| `M` | 8,000 | Standard feature slice, schema + validator + tests |
| `L` | 14,000 | Multi-file subsystem, CI workflow suite, or FFI bridge |
| `XL` | 22,000 | Cross-layer integration with E2E verification |
| `XXL` | 32,000 | Complex core engine milestone (split if avoidable) |

- Reserve **~15%** of every budget for final validation, tests, and ledger updates.
- Never sacrifice quality or test coverage to fit a ceiling: if insufficient, **stop, explain, propose splitting or raising the ceiling, and obtain approval**.

## 2. Pre-Subphase Context Discipline
1. Read `docs/PROJECT_STATUS.md` and relevant `REQUIREMENT_TRACEABILITY.md` rows first.
2. Search with targeted symbol/line queries (`rg -n`); read only needed line ranges (<150 lines) instead of full files.
3. Rely on `git diff` and incremental status summaries rather than re-reading unchanged code.
4. Batch independent reads/edits in parallel tool calls.

## 3. Telemetry & Calibration Policy
- Record every completed subphase in [`tooling/token_ledger.jsonl`](../../tooling/token_ledger.jsonl).
- **Distinguish Estimated vs. Measured:** Mark `"measurement_mode": "estimated"` whenever exact provider token telemetry is unavailable in tool runtime, and `"measured"` only when actual provider/tokenizer counts are observed.
- Recalibrate future phase estimates after each completed phase using recorded variance.
