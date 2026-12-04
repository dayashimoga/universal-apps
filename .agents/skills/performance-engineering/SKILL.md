---
name: performance-engineering
description: Use when profiling startup latency, frame pacing (60 FPS target), memory budgets, indexing throughput, or benchmark regression suites.
---

# Performance Engineering

1. Measure real baselines before optimizing (frame time, cold start, SQLite/FTS5 query latency, AST indexing throughput).
2. Enforce Road Rush 60 FPS (`<= 16.6 ms` frame budget) with zero per-frame allocations in hot simulation loops.
3. Enforce sub-second incremental indexing in TokenPilot and fluid scrolling/calendar rendering in Chrono.
4. Record before/after benchmark numbers without extrapolation.
