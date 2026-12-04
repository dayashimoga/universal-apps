# Chrono — Product Requirements Specification (`CH-01` .. `CH-12`)

- **`CH-01` Hybrid Architecture:** Flutter UI across desktop/mobile/web + Rust `chrono-core` engine + SQLite storage + RFC 5545 ICS compatibility.
- **`CH-02` Complete Views:** Day, Week, Workweek, Month, Quarter, Year, Multi-Year, Agenda, and Timeline with instant navigation & search.
- **`CH-03` Unlimited Navigation & Comparison:** Navigate arbitrary past/future years cleanly, multi-date search, and side-by-side period diffs.
- **`CH-04` Multi-Calendar Systems:** Proleptic/Gregorian, ISO-8601 week numbering, configurable weekends/first-day-of-week, Julian 1582 cutover, Tabular Islamic (Hijri), Hebrew, and astronomical Lunar phase metrics.
- **`CH-05` Productivity Suite:** Events, RFC 5545 RRULE + EXDATE/RDATE exceptions, tasks, deadlines, milestones, and local reminders.
- **`CH-06` Strict Arithmetic Separation:** `CalendarDelta` (calendar units respecting month-end/leap policies) vs. `ExactDuration` (elapsed SI seconds across DST).
- **`CH-07` Date & Workday Calculators:** Date diffs, offsets, compound intervals, inclusive/exclusive bounds, business days with custom weekends & regional holidays.
- **`CH-08` Edge-Case Precision:** 4/100/400 leap rule, Feb 29 policies, month-end clamp/overflow/preserve, IANA DST gap/fold policies, and Oct 1582 reform awareness.
- **`CH-09` Pattern Discovery:** Weekday patterns, nth weekday, Friday 13th finder, matching yearly calendars, weekday distributions, age/fiscal/academic calculators, and verified reference milestones.
- **`CH-10` World Planner & Sync:** Multi-TZ planner, ICS/JSON/CSV import/export, local backups, shareable summaries, and optional file/CalDAV adapters.
- **`CH-11` Themes & Customization:** 8 curated themes (`Aurora`, `Glass`, `Neon`, `Minimal`, `Nature`, `Pastel`, `Dark Pro`, `Classic`), custom typography/layouts, widgets & visualizations.
- **`CH-12` Reference-Vector Validation:** Authoritative independent test suite validating calendar conversions, DST transitions, leap/month-end rules, and RFC 5545 compliance.
