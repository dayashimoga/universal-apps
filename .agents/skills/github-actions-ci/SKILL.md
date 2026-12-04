---
name: github-actions-ci
description: Use when authoring or modifying .github/workflows/, path filters, workflow_dispatch matrices, runner setups, or artifact jobs.
---

# GitHub Actions CI Engineering

1. Read `platform/app-registry/registry.yaml` and `docs/PLATFORM_COMPATIBILITY.md` so CI jobs stay registry-driven and honest.
2. Enforce least-privilege `permissions:` (`contents: read` default), concurrency cancellation on PRs, and dependency caching.
3. Build only affected apps on push/PR via path filtering; always support manual `workflow_dispatch` (`app=all|<app>`, platforms, mode, version).
4. Never combine multiple apps or nest ZIPs inside one artifact; each app/platform outputs its own artifact + `manifest.json` + `SHA256SUMS.txt`.
