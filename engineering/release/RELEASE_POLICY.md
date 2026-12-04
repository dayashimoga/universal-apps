# Release & Artifact Policy

## 1. Versioning
- Independent SemVer (`MAJOR.MINOR.PATCH[-prerelease]`) per app via `apps/<app>/VERSION`, plus monorepo platform versioning for shared tooling.
- Standalone tags use `v<semver>` in standalone repos and `<app>-v<semver>` in `universal-apps`.

## 2. Per-App / Per-Platform Artifact Rules
- **No combined mega-ZIPs or nested ZIPs.** Every app + platform target produces its own standalone downloadable artifact.
- Every release artifact directory includes:
  1. Target binary/package (e.g., `.apk`, `.aab`, `.vsix`, `.exe`/`.pck`, Linux tarball, macOS `.app.zip`, Chrono web bundle)
  2. `manifest.json` (`app`, `version`, `platform`, `commit_sha`, `build_mode`, `signing_status`, `built_at_utc`)
  3. `SHA256SUMS.txt` checksum file
  4. Build log summary & test report (`junit`/JSON summary)

## 3. Signing Honesty
- Never label an unsigned or debug-signed build as production-signed.
- `signing_status` must explicitly report one of: `signed-release`, `debug-signed`, `ad-hoc`, or `unsigned`.
- iOS `.ipa` release signing requires valid Apple certificate + provisioning secrets; absent secrets produce unsigned Xcode/archive verification only or skip IPA publication explicitly.
