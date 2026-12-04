# Chrono

Precision Calendar & Date Intelligence Platform built with **Flutter** and a **Rust** (`chrono-core`) calculation, recurrence, timezone, and RFC 5545 ICS engine backed by **SQLite**.

## Core Guarantees
- Strict type-level separation of **Calendar Arithmetic** (`CalendarDelta`: years/months/days with explicit month-end/Feb 29 policies) vs. **Elapsed-Time Arithmetic** (`ExactDuration`: exact SI seconds across IANA DST transitions).
- Unlimited past/future Proleptic Gregorian navigation, ISO-8601 week numbering, Julian historical October 1582 reform, Tabular Islamic (Hijri), Hebrew calendar, and astronomical Moon phase calculations.
- Local-first SQLite event/task persistence + RFC 5545 `RRULE`/`EXDATE`/`RDATE`/`ICS` import & export.

## Quick Start

```bash
# Run Rust core tests & clippy
cargo test --manifest-path rust/Cargo.toml --all-targets
cargo clippy --manifest-path rust/Cargo.toml --all-targets -- -D warnings

# Run Flutter analysis & tests
flutter analyze
flutter test --coverage
```

## Documentation
- [Product Requirements](docs/PRODUCT_REQUIREMENTS.md)
- [Technical Architecture](docs/TECHNICAL_ARCHITECTURE.md)
- [UI/UX & Design System](docs/UI_SPEC.md)
- [Security & Privacy](docs/SECURITY.md)
- [Changelog](CHANGELOG.md)
