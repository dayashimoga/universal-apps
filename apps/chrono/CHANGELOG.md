# Chrono Changelog

Append-only history for `apps/chrono`.

## [Unreleased]

### 2026-12-04 — Stage 7 / Phase 7.1 / Subphase 7.1.1 (Date Engine Foundation)
- Authored standalone documentation (`README.md`, `CHANGELOG.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/TECHNICAL_ARCHITECTURE.md`, `docs/UI_SPEC.md`, `docs/SECURITY.md`).
- Initialized multi-platform Flutter shell (`windows`, `linux`, `macos`, `web`, `android`, `ios`) and Rust workspace (`rust/chrono-core`, `rust/chrono-cli`).
- Implemented strict `CalendarDelta` vs. `ExactDuration` engines, Proleptic Gregorian / ISO-8601 / Julian 1582 reform / Tabular Hijri / Hebrew / Moon phase conversions, IANA `chrono-tz` DST gap/fold handling, custom business-day/holiday engine, Friday-13th/matching-year pattern discovery, RFC 5545 `RRULE`/`EXDATE`/`RDATE` & `ICS` codec, and C-ABI FFI bridge.
- Verified independent reference test vectors (`>90%` Rust line coverage via `cargo llvm-cov`), `clippy`, `flutter analyze`, and `flutter test`.

### 2026-12-04 — Stage 7 / Phase 7.2 / Subphase 7.2.1 (Chrono Complete)
- Added `rusqlite` SQLite event/task/ICS persistence (`rust/chrono-core/src/store.rs`, `91.30%` cov) + JSON/FFI handlers (`store_upsert`, `store_list`, `store_delete`).
- Built pure-Dart parity engine (`lib/core/date_math.dart`), conditional C-ABI FFI bridge (`lib/core/chrono_ffi*.dart`), reactive productivity repository (`lib/data/chrono_repository.dart`), and 8 WCAG-AA curated themes + typography scaling (`lib/theme/chrono_themes.dart`).
- Built interactive Flutter UI covering all 9 calendar views (`calendar_views.dart`), calculators & pattern insights (`intelligence_views.dart`), multi-TZ planner, ICS/JSON/CSV import/export & Theme Studio (`planner_and_studio.dart`, `main.dart`).
- Verified `7/7` Rust tests (**90.88%** line coverage via `cargo llvm-cov`), `0` clippy warnings, `flutter analyze` clean, `3/3` Flutter tests (**91.13%** Dart LCOV coverage), and `flutter build web --release`.

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.1
- Upgraded `rusqlite` to `0.43` (`libsqlite3-sys v0.40.0`) resolving `RUSTSEC-2026-0459` and migrated `chrono-core/src/tz.rs` from `chrono`/`chrono-tz` to `jiff v1.1.0` (`tzdb-bundle-always`), resolving `RUSTSEC-2026-0543`/`0555`.
- Verified `cargo audit` clean (`0` vulnerabilities, `0` warnings), `clippy` clean, and `7/7` Rust tests (**90.18%** line coverage).

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.2
- Expanded `chrono-core/tests/reference_vectors.rs` (DST `ShiftBackward`/`StrictError`, full moon-phase cycle, `RRULE` filters, and `lib.rs` JSON dispatcher edge cases), lifting Rust line coverage to **92.37%**.
- Verified `cargo audit`, `clippy`, `llvm-cov >= 90%`, Dart LCOV `>= 90%`, and live green GitHub Actions builds across `web`, `linux`, `windows`, `macos`, `android`, and `ios` (`777f0ff`).

### 2026-12-05 — Stage 11 / Phase 11.1 / Subphase 11.1.3
- Added self-contained standalone `.github/workflows/ci.yml` (`cargo audit`, `cargo llvm-cov >= 90%`, `clippy`, `flutter analyze`, Dart `lcov >= 90%`, Web release build).
