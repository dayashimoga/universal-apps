# Global Engineering Contract

Binding across `universal-apps` and all standalone repositories (`road-rush`, `chrono`, `tokenpilot`).

## 1. Non-Negotiable Rules
1. **No Fake Completeness:** Never present stubbed, dummy, or placeholder behavior as finished.
2. **No Hardcoded Sample Data:** Production views/calculators/engines must never masquerade hardcoded sample data as live computed output.
3. **No Dead Controls:** Every visible button, menu item, shortcut, and navigation link must perform its advertised function end-to-end.
4. **No Swallowed Errors or Exposed Secrets:** Errors must surface explicitly with safe recovery; zero secrets, tokens, or private keys in source, logs, or artifacts.
5. **Evidence-Only Claims:** Never fabricate test passes, coverage percentages, signing status, or platform compatibility. Only report observed tool outputs after the final edit.
6. **Least-Change Discipline:** Never rewrite working functionality unnecessarily; protect existing comments/docstrings unless scoped to the change.
7. **Traceability:** Every feature traces `Requirement -> UI -> Implementation -> Persistence/Integration -> Tests -> Documentation -> Evidence`.
8. **Mocks Isolation:** Mocks/fixtures belong strictly to isolated unit tests and never count as proof of live external integration.

## 2. Hierarchy & Execution Protocol
`STAGE -> PHASE -> SUBPHASE -> TASKS`
- Execute **one subphase at a time**, validate it completely, and emit the full Completion Report.
- Stop and obtain explicit user approval before entering the next **Phase** (or whenever scope, architecture, or token ceiling changes).
- Never skip incomplete criteria or exceed approved scope silently.

## 3. Definition of Ready (DoR)
Before starting any subphase:
- [ ] Unique Subphase ID (`S<stage>-P<phase>-SP<subphase>`), objective, scope, and exclusions defined.
- [ ] Dependencies and blockers verified (missing credentials/hardware flagged explicitly).
- [ ] Complexity tier and token ceiling assigned (`TOKEN_EFFICIENCY_GUIDE.md`).
- [ ] Acceptance criteria, test plan, and rollback strategy stated.

## 4. Definition of Done (DoD)
Before marking any subphase `DONE`:
- [ ] 100% of mandatory tests pass after final edit; >90% meaningful coverage on core/critical paths.
- [ ] Zero unresolved Critical/High defects or dead UI controls.
- [ ] Security, lint, and static checks pass with zero exposed secrets.
- [ ] `REQUIREMENT_TRACEABILITY.md`, `PROJECT_STATUS.md`, `TODO.md`, and `CHANGELOG.md` updated append-only.
- [ ] Git commit clean; token budget vs. estimated/measured usage recorded.
