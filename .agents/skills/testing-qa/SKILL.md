---
name: testing-qa
description: Use when writing test plans, unit/integration/E2E/regression suites, checking >90% core coverage, or validating quality gates.
---

# Testing & Quality Assurance

1. Follow `docs/TEST_STRATEGY.md`: 100% pass rate on mandatory suites and >90% meaningful coverage on core engines.
2. Keep mocks strictly in isolated unit tests; require real DB/FFI/CLI/UI execution for integration and release gates.
3. Run the relevant test suite **after the final edit** and report only directly observed counts, assertions, and failures.
4. For Chrono, validate calculations against independent external reference vectors; for Road Rush, run headless traffic-solvability simulations.
