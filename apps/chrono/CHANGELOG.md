# Chrono Changelog

Append-only history for `apps/chrono`.

## [Unreleased]

### 2026-12-04 — Stage 7 / Phase 7.1 / Subphase 7.1.1 (Date Engine Foundation)
- Authored standalone documentation (`README.md`, `CHANGELOG.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/TECHNICAL_ARCHITECTURE.md`, `docs/UI_SPEC.md`, `docs/SECURITY.md`).
- Initialized multi-platform Flutter shell (`windows`, `linux`, `macos`, `web`, `android`, `ios`) and Rust workspace (`rust/chrono-core`, `rust/chrono-cli`).
- Implemented strict `CalendarDelta` vs. `ExactDuration` engines, Proleptic Gregorian / ISO-8601 / Julian 1582 reform / Tabular Hijri / Hebrew / Moon phase conversions, IANA `chrono-tz` DST gap/fold handling, custom business-day/holiday engine, Friday-13th/matching-year pattern discovery, RFC 5545 `RRULE`/`EXDATE`/`RDATE` & `ICS` codec, and C-ABI FFI bridge.
- Verified independent reference test vectors (`>90%` Rust line coverage via `cargo llvm-cov`), `clippy`, `flutter analyze`, and `flutter test`.
