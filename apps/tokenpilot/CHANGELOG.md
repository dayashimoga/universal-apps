# TokenPilot Changelog

Append-only history for `apps/tokenpilot`.

## [Unreleased]

### 2026-12-04 — Stage 1 / Phase 1.1 / Subphase 1.1.1
- Authored standalone `README.md`, `CHANGELOG.md`, `docs/PRODUCT_REQUIREMENTS.md`, `docs/TECHNICAL_ARCHITECTURE.md`, `docs/SECURITY.md`, and `docs/UI_SPEC.md`.

### 2026-12-04 — Stage 1 / Phase 1.2 / Subphase 1.2.1
- Implemented Rust workspace (`crates/Cargo.toml`, `tp-core`, `tp-cli`) with JSON-RPC 2.0 stdio server (`health.ping`, `workspace.info`).
- Implemented `pnpm` workspace (`packages/tp-extension`, `packages/tp-webview` Svelte 5 shell, `packages/tp-mcp` stdio server) and verified `.vsix` packaging (`tokenpilot.vsix`).
