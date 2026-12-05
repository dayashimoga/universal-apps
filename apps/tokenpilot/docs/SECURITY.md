# TokenPilot — Security & Privacy Specification

## 1. Local-First Privacy Guarantees
- **Zero Cloud Requirement:** Repository indexing, AST parsing, SQLite/FTS5 search, knowledge graph rendering, memory persistence, and conservative/balanced/aggressive rule+structural prompt compression execute **100% locally** with zero network calls.
- **Explicit Upload Authorization:** External LLM/embedding provider integrations are **opt-in and disabled by default** (`privacy.localOnly: true`). Any remote API call requires explicit user toggle + per-provider API key stored in VS Code `SecretStorage` (never plaintext workspace JSON).
- **Pre-Transmission Secret Redaction:** Before any optional external request, `tp-core` runs secret/credential pattern redaction (API tokens, PEM headers, `.env` values) and surfaces a preview warning.

## 2. Database & Workspace Isolation
- Index storage lives inside `.tokenpilot/index.db` (ignored by Git via `.gitignore`) or user-configured app storage.
- Path traversal outside the active workspace root is rejected by `tp-core`'s canonical path sanitizer.
- MCP server and extension bridge execute strictly over local `stdio`. When the user explicitly invokes `tokenpilot serve`, the local HTTP/WebSocket daemon binds exclusively to loopback (`127.0.0.1`, refusing non-loopback addresses when `local_only=true` unless `--allow-remote` is explicitly passed) and enforces canonical path sanitization on static assets.

## 3. Dependency & Binary Integrity
- Rust crates audited via `cargo audit`; Node/TypeScript dependencies audited via `pnpm audit --prod`.
- Every release artifact (`.vsix` and `tokenpilot` CLI binaries) ships with `manifest.json` and `SHA256SUMS.txt`.
