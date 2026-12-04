# Chrono — Security & Privacy Policy

1. **Local-First Computation & Storage:** All date calculations, calendars, IANA timezone conversions, pattern discovery, ICS parsing, and SQLite storage execute locally on-device with zero required external API calls.
2. **Zero Embedded Secrets:** No credentials, tokens, or sync keys are stored in source files or default configs (`tooling/secret_scan.py` enforced).
3. **Explicit Opt-In Sync Boundaries:** External file or CalDAV synchronization occurs strictly on explicit user trigger using documented protocol adapters without background telemetry.
