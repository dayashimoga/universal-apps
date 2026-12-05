# ADR-0003: Supply-Chain Hardening & `chrono`/`chrono-tz` Migration to `jiff`

- **Status:** Accepted
- **Date:** 2026-12-05
- **Stage / Phase:** Stage 11 / Phase 11.1 / Subphase 11.1.1

## Context
Running `cargo audit` against the V1 baseline Rust workspaces surfaced two categories of supply-chain risk:
1. **`RUSTSEC-2026-0459` (CVSS 6.8 Medium, `libsqlite3-sys 0.30.1`):** Both `apps/tokenpilot/crates` (`tp-core`) and `apps/chrono/rust` (`chrono-core`) depended on `rusqlite 0.32` with `bundled`, pulling vulnerable SQLite C bindings (`CVE-2026-119375`, requires `libsqlite3-sys >= 0.39.0`).
2. **`RUSTSEC-2026-0543` (`chrono` unmaintained) & `RUSTSEC-2026-0555` (`chrono-tz` unmaintained):** `chrono-core` depended on `chrono 0.4` and `chrono-tz 0.10` exclusively inside `src/tz.rs` for IANA timezone loading, DST gap/fold resolution, and epoch conversion.

## Decisions
1. **Upgrade `rusqlite` to `0.43` (`bundled`)** across both `apps/tokenpilot/crates` and `apps/chrono/rust`, pulling patched `libsqlite3-sys >= 0.39.0` and resolving `RUSTSEC-2026-0459`.
2. **Migrate `chrono-core/src/tz.rs` directly from `chrono` + `chrono-tz` to `jiff = "1.1"`** with features `["serde", "tzdb-bundle-always"]`:
   - `jiff` provides Temporal-inspired calendar/zoned precision, active maintenance, clean DST `AmbiguousTimestamp::{Unambiguous, Fold, Gap}` handling, and bundled TZDB (`tzdb-bundle-always`) so Windows, Android, macOS, Linux, and WASM targets resolve IANA timezones identically without host `/usr/share/zoneinfo`.
   - Keep `chrono-core` public structs (`ResolvedZonedTime`, `CalendarVsElapsedResult`) and C-ABI JSON RPC contracts unchanged.

## Alternatives Considered
- **Suppress `RUSTSEC-2026-0543`/`0555` in `.cargo/audit.toml` while deferring migration:** Rejected because only `src/tz.rs` (~180 LOC) used `chrono`/`chrono-tz`, making clean direct migration cheaper and eliminating all advisory warnings.

## Consequences
- **Positive:** Both Rust workspaces pass `cargo audit` with **0 vulnerabilities and 0 warnings**; bundled `jiff-tzdb` guarantees deterministic TZDB behavior across all desktop/mobile targets.
- **Constraints Noted:** `rusqlite 0.43` requires Rust `>= 1.89.0` and `jiff 1.1` requires Rust `>= 1.85` (both satisfied by CI `dtolnay/rust-toolchain@stable` and local `rustc 1.99.1`).
