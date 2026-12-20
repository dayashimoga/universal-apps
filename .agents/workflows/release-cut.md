# Workflow: Tagged App Release Cut (`release-cut`)

Step-by-step release checklist for cutting SemVer releases in `universal-apps` and syncing standalone repositories.

## 1. Pre-Release Alignment & Audit
1. Confirm all targeted subphases are marked `[x]` in `docs/PROJECT_STATUS_V3.md` and `main` working tree is clean.
2. Verify version alignment across every manifest for the target app (`<X.Y.Z>`):
   - **TokenPilot:** `apps/tokenpilot/VERSION`, `crates/Cargo.toml`, `packages/tp-extension/package.json`, `packages/tp-webview/package.json`, `packages/tp-mcp/package.json`
   - **Chrono:** `apps/chrono/VERSION`, `rust/Cargo.toml`, `pubspec.yaml` (`<X.Y.Z>+<build>`)
   - **Godot Games (`road-rush`, `aether-drift`, `circuit-breaker`, `orbital-foundry`):** `apps/<id>/VERSION`, `apps/<id>/project.godot` (`config/version="<X.Y.Z>"`)
3. Run platform & audit checks:
   ```powershell
   uv run --project platform pytest platform/tests
   uv run --project platform python platform/app-registry/validator.py
   uv run --project platform python platform/app-registry/ledger_audit.py
   uv run --project platform python tooling/secret_scan.py
   ```
4. Confirm zero dependency advisories (`cargo audit`, `pnpm audit --prod`), `>= 90%` core coverage, and `SSIM >= 0.97` (for Godot games with visual baselines).

## 2. Changelog, Commit & Standalone Subtree Sync
1. Update `CHANGELOG.md` and `apps/<id>/CHANGELOG.md` with release notes and verified test/artifact metrics.
2. Commit version/changelog changes to `main` and push `origin main`.
3. Confirm `Master All-App CI/CD` passes green on the release commit with all expected platform artifacts.
4. Sync standalone repositories via `repository-publisher` and verify idempotency:
   ```powershell
   uv run --project platform python platform/repository-publisher/publisher.py --owner dayashimoga --app <id> --execute
   uv run --project platform python platform/repository-publisher/publisher.py --owner dayashimoga --app <id> --execute
   ```
   - Second run **must** return `"status": "skipped-unchanged"`.

## 3. Tag & Release Verification
1. Create and push the matching release tag to trigger `.github/workflows/release-apps.yml`:
   - `git tag <app-id>-v<X.Y.Z>` (e.g., `tokenpilot-v0.2.0`, `chrono-v0.2.0`, `road-rush-v0.2.0`, `aether-drift-v0.2.0`)
   - `git push origin <app-id>-v<X.Y.Z>`
2. Verify `release-apps.yml` completes `success` and attaches all built binaries via `actions/download-artifact@v4` + `softprops/action-gh-release@v2`.
3. Verify signing status honestly (`unsigned` / `debug-signed` / `signed`) in each artifact's manifest and release notes. Never claim production store signing unless real signing secrets ran in CI.
