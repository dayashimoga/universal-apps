# TokenPilot

Local-first, privacy-conscious AI Development Efficiency Platform for **Antigravity** and **VS Code**, built with **Rust** (`tree-sitter`, SQLite/FTS5, tokenizers), **TypeScript**, **Svelte**, **MCP**, and a cross-platform **CLI**.

## Goal
Minimize unnecessary AI tokens, repeated codebase scans, and context rediscovery—without sacrificing correctness, creativity, security, or engineering quality.

## Core Pillars
- **Prompt Intelligence:** Capture prompts via supported IDE/CLI/MCP integrations; extract objectives, requirements, constraints, decisions, and acceptance criteria; compress redundantly worded prompts across Conservative/Balanced/Aggressive modes with tokenizer-exact counts, retention checks, side-by-side editing, and audit logs.
- **Project Knowledge Graph:** Incremental, Git-aware Tree-sitter AST + dependency/call/traceability graph persisted in SQLite/FTS5 with an interactive dark graph explorer.
- **Persistent Project Memory:** Version-, source-, and freshness-aware storage of architecture, contracts, file summaries, subphase status, verified fixes, and limitations—never trusting stale summaries over live source code.
- **Context & Development Intelligence:** Hybrid exact-symbol + FTS5 + dependency-aware context packing, blast-radius change-impact analysis, RCA memory, refactoring/security review, focused test selection, and supported model/local-LLM/MCP routing.
- **Analytics & Privacy:** Local-only indexing and optimization requiring zero paid cloud services; explicit authorization gates before any external transmission; clear separation of measured provider usage vs. estimated savings.

## Documentation
- [Product Requirements](docs/PRODUCT_REQUIREMENTS.md)
- [Technical Architecture](docs/TECHNICAL_ARCHITECTURE.md)
- [Security & Privacy](docs/SECURITY.md)
- [UI/UX & Design System](docs/UI_SPEC.md)
- [Changelog](CHANGELOG.md)
