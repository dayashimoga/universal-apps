---
name: architecture-design
description: Use when designing app modules, cross-layer interfaces, FFI/IPC boundaries, or authoring Architecture Decision Records (ADRs).
---

# Architecture Design

1. Read `docs/TECHNICAL_ARCHITECTURE.md` and existing `docs/adr/ADR-*.md` before proposing structural changes.
2. Enforce strict vertical isolation: zero cross-app imports (`apps/road-rush`, `apps/chrono`, `apps/tokenpilot`).
3. Separate deterministic core logic (GDScript `sim/`, Rust `chrono-core`, Rust `tp-core`) from UI/presentation shells.
4. Record significant technical choices as a numbered ADR in `docs/adr/` with context, decision, alternatives, and consequences.
