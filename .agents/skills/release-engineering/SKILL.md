---
name: release-engineering
description: Use when cutting releases, generating manifests/checksums, verifying Apple/Android signing, or running standalone repository subtree publishing.
---

# Release & Standalone Publishing

1. Follow `engineering/release/RELEASE_POLICY.md` and `docs/PLATFORM_COMPATIBILITY.md`.
2. Verify `signing_status` accurately (`signed-release`, `debug-signed`, `ad-hoc`, or `unsigned`); never claim a signed IPA without valid provisioning/cert verification.
3. Run `platform/repository-publisher` dry-run checks before pushing subtree splits to standalone repositories (`road-rush`, `chrono`, `tokenpilot`).
4. Verify anti-loop guards (`Source-Commit` / tree-SHA comparison) prevent redundant commits or CI recursion.
