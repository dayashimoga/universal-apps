# Build and Release Guide

## 1. Registry-Driven Build & Test Commands
All CI and local orchestrators read [`platform/app-registry/registry.json`](../platform/app-registry/registry.json):

```powershell
# Validate registry & check app directories
uv run --project platform platform/app-registry/validator.py --check-dirs

# Dry-run build and test plans
uv run --project platform platform/build-orchestrator/build_orchestrator.py --app all --mode release
uv run --project platform platform/test-orchestrator/test_orchestrator.py --app all

# Dry-run standalone subtree publishing
uv run --project platform platform/repository-publisher/publisher.py --app all --owner dayashimoga
```

## 2. Standalone GitHub Repositories
Each app under `apps/<id>/` is automatically mirrored to its standalone repository via loop-safe `git subtree split`:
- Master monorepo: `https://github.com/dayashimoga/universal-apps`
- Road Rush: `https://github.com/dayashimoga/road-rush`
- Chrono: `https://github.com/dayashimoga/chrono`
- TokenPilot: `https://github.com/dayashimoga/tokenpilot`

## 3. Release Artifacts & Signing Policy
Per [`engineering/release/RELEASE_POLICY.md`](../engineering/release/RELEASE_POLICY.md) and [`docs/PLATFORM_COMPATIBILITY.md`](PLATFORM_COMPATIBILITY.md), every app/platform target outputs its own standalone artifact directory containing the binary/package, `manifest.json`, and `SHA256SUMS.txt`. Signing status is always explicitly reported (`signed-release`, `debug-signed`, `ad-hoc`, or `unsigned`).
