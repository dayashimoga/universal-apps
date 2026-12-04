---
name: app-implementation
description: Use when implementing production features inside apps/road-rush, apps/chrono, apps/tokenpilot, or platform/ tooling.
---

# Application Implementation

1. Verify Subphase DoR in `engineering/contracts/ENGINEERING_CONTRACT.md` and read only targeted files (`rg -n` + bounded `read_file`).
2. Keep functions small, single-purpose, and free of duplicated logic or placeholder stubs.
3. Wire every UI control to real state, persistence, and error/loading/empty states—never fake data.
4. Write unit and integration tests alongside the feature and confirm 100% pass before reporting.
