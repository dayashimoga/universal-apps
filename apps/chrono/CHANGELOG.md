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

### 2026-12-05 — Stage 14 / Phase 14.1 / Subphase 14.1.1
- Completed live UTF-8 `package:ffi` marshaling (`lib/core/chrono_ffi_native.dart`), extended Rust `ChronoStore` (`store.rs`/`lib.rs`) with `preferences`, `hour`, `rdates`, and `store_replace`/`pref_*` ops, and wired `exdates`/`rdates`/`max_instances` into `rrule_expand`.
- Replaced in-memory `ChronoRepository` storage with cross-platform persistence (`chrono_storage_io.dart` SQLite FFI / atomic JSON fallback + `chrono_storage_web.dart` `window.localStorage`) persisting events, tasks, theme, font scale, and calendar settings across restarts.
- Implemented full RFC 5545 `RRULE` + `EXDATE` + `RDATE` expansion (`lib/core/rrule_engine.dart`) across calendar views and New Event recurrence picker.
- Verified `cargo audit` (0/40 CVEs), `cargo clippy`, `cargo llvm-cov` (**91.62%**), `flutter analyze`, `flutter test --coverage` (`5/5`, **93.22%** Dart LCOV), and `flutter build web --release`.

### 2026-12-05 — Stage 14 / Phase 14.1 / Subphase 14.1.2
- Built natural-language quick-add parser (`lib/core/nl_parser.dart`) with live parsed preview pill in Calendar view (`calendar_views.dart`).
- Added constrained rich `EventEditorSheet` (`lib/features/planner/event_editor_sheet.dart`) with start/end times, all-day toggle, color categories, visual `RRULE` builder, one-click `EXDATE` skip occurrence, reminders, and SQLite `meta_json` persistence (`store.rs`, `chrono_storage_io.dart`).
- Added 6 toggleable Regional Holiday Packs (`lib/core/holiday_packs.dart`: `US`, `IN`, `UK`, `EU`, `JP`, `ISO`) wired into Calendar entries, Planner toggles, and Business Day calculations.
- Verified `cargo audit` (0/40 CVEs), `cargo llvm-cov` (**91.60%**), `flutter analyze`, `flutter test --coverage` (`6/6`, **92.06%** LCOV), and `flutter build web --release`.

### 2026-12-05 — Stage 14 / Phase 14.1 / Subphase 14.1.3 (Phase 14.1 Complete)
- Added local reminder engine & interactive in-app Reminder Banner (`lib/core/reminder_queue.dart`, `main.dart`) with persistent dismissal keys (`chrono_repository.dart`).
- Added cross-platform `.ics`/`.json`/`.csv` file save & load (`lib/data/chrono_file_io*.dart`) and opt-in CalDAV sync adapter (`lib/data/caldav_adapter*.dart`) with explicit `idle`/`offline`/`error`/`success` state handling and zero password persistence (`planner_and_studio.dart`).
- Verified `flutter analyze` clean, `8/8` Flutter tests (**90.28%** Dart LCOV), and `flutter build web --release`.

### 2026-12-05 — Stage 14 / Phase 14.2 / Subphase 14.2.1
- Upgraded `lib/theme/chrono_themes.dart` (`Aurora`..`Classic`) with atmospheric multi-stop gradients, tabular numerals, Material 2021 font-scale geometry, and `contrastRatio` WCAG 2.1 AA validation (`>= 4.5:1`).
- Added `lib/theme/chrono_surfaces.dart` (`ChronoAtmosphericBackground`, `ChronoGlassPanel` `BackdropFilter` blur) and wired smooth `AnimatedTheme` transitions (`main.dart`) + swatch/WCAG contrast chips in Theme Studio (`planner_and_studio.dart`).
- Verified `flutter analyze` clean, `9/9` Flutter tests (**90.76%** Dart LCOV), and `flutter build web --release`.

### 2026-12-05 — Stage 14 / Phase 14.2 / Subphase 14.2.2
- Rebuilt Calendar workspace into adaptive 3-pane layout (`calendar_views.dart`, `calendar_sidebars.dart`, `moon_phase_painter.dart`): collapsible Mini-Month + Category/Holiday filters + Upcoming Deadlines on left, zero-cutoff proportional Month grid with multi-day spanning bars & Day/Week current-time line + slot quick-create in center, and `MoonPhasePainter` + ISO/Julian/Hijri/Hebrew Day Inspector on right.
- Verified `flutter analyze` clean, `9/9` Flutter tests across Desktop (`1440x900`), Tablet (`800x600`), and Mobile (`390x844`) with zero RenderFlex overflows, and `flutter build web --release`.

### 2026-12-05 — Stage 14 / Phase 14.2 / Subphase 14.2.3 (Phase 14.2 & Stage 14 Complete)
- Added `DstTimelineDiagramCard`, `WeekdayDistributionChart`, and `ChronoMoonDialCard` (`lib/features/calculators/intelligence_charts.dart`) + responsive Mobile dropdown constraints (`intelligence_views.dart`).
- Added interactive 24h Multi-Timezone Overlap Heatmap (`lib/features/planner/timezone_heatmap.dart`, `planner_and_studio.dart`) with emerald Golden Hour highlights and UTC slot selection.
- Verified `flutter analyze` clean, `10/10` Flutter tests (**91.61%** Dart LCOV, zero overflow across `1440x900`/`800x600`/`390x844`), `flutter build web --release`, and live headless Chrome visual E2E (`E2E_ERRORS: []`) across Aurora, Neon, Calculators, Planner Heatmap, and Mobile.
