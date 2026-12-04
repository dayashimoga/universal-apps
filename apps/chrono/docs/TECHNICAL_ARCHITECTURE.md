# Chrono — Technical Architecture

## 1. Hybrid Topology (`Flutter UI` + `Rust chrono-core` + `SQLite`)

```text
+-------------------------------------------------------------------+
| Flutter UI (lib/) — Adaptive Views, Calculators, 8 Themes, Charts |
+--------------------------+-----------------------+----------------+
                           | JSON over C-ABI FFI   | SQLite (drift / sqlite3)
                           v                       v
+--------------------------+-------+   +-----------+----------------+
| rust/chrono-core/                |   | Local Persistent Store     |
|  - arithmetic (Calendar vs Exact)|   |  - events, tasks, reminders|
|  - calendars (Greg/ISO/Jul/Hij/  |   |  - settings, themes, tz    |
|    Hebrew/Lunar)                 |   +----------------------------+
|  - tz (IANA DST gaps/folds)      |
|  - workdays, patterns, rrule, ics|
+----------------------------------+
```

## 2. Strict Separation Invariant (`rust/chrono-core/src/arithmetic.rs`)
- `add_calendar_delta(date, CalendarDelta { years, months, days }, MonthEndPolicy, Feb29Policy)` resolves calendar fields first before wall-clock timezone localization.
- `add_exact_duration(utc_timestamp, ExactDuration { seconds })` adds exact elapsed SI seconds in UTC regardless of local wall-clock DST jumps.
- Never conflates elapsed `86,400 s` with `1 calendar day` across spring-forward/fall-back transitions (`tz.rs`).
