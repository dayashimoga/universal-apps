# Platform Compatibility Matrix

Policy: **Never claim support or signing for a target unless it is genuinely built, packaged, and verified.** Unsupported or unprovisioned steps are explicitly marked `unsigned`, `host-blocked`, or `ci-only`.

## 1. Host Environment vs. CI Runner Capability

| Capability | Local Host (`Windows 11 x64`) | CI Runners (`GitHub Actions`) | Notes |
|---|---|---|---|
| **Git / Subtree** | Supported (`2.56.1`) | `ubuntu-latest` | Canonical repo + standalone repo sync |
| **Rust (`rustc`/`cargo`)** | Supported (`1.99.1`, GNU + `wasm32`) | `ubuntu`, `windows`, `macos` | Local uses `x86_64-pc-windows-gnullvm` |
| **Node / pnpm** | Supported (`Node 25.8`, `pnpm 12.23`) | `ubuntu`, `windows`, `macos` | TokenPilot extension, Svelte, tooling |
| **Python (`uv`)** | Supported (`uv 0.9.5`, Py `3.12`/`3.14`) | `ubuntu-latest` | Platform orchestrators & validators |
| **Flutter (`3.38.4`)** | Web & Dart tests `[√]` | `ubuntu`, `windows`, `macos` | Local Android blocked (no `cmdline-tools`/`ANDROID_HOME`); local Windows native blocked (no VS C++ workload) |
| **Godot 4** | **Not installed locally** | `ubuntu`, `windows`, `macos` | Pure GDScript chosen; headless tests & multi-OS exports run on CI (or locally once Godot 4.3+ CLI is installed) |
| **Podman** | Installed (`6.1.4`, stopped) | Native container / runners | Hyper-V machine management requires Hyper-V Admin rights |

## 2. Per-Product Target Matrix

### Road Rush (`apps/road-rush`)
| Platform | Artifact | CI Runner | Signing Status | Verification Method |
|---|---|---|---|---|
| **Windows x64** | `.exe` + `.pck` + manifest/SHA256 | `windows-latest` | Unsigned (unless cert secret set) | Headless GUT/GDScript suite + launch smoke test |
| **Linux x64** | ELF binary + `.pck` tarball | `ubuntu-latest` | N/A | Headless test suite + Xvfb launch & screenshot check |
| **macOS Universal** | `.app` zip | `macos-latest` | Ad-hoc/unsigned unless Apple cert secret set | Bundle structure + headless suite |
| **Android** | `.apk` & `.aab` | `ubuntu-latest` | Debug-signed by default; release-signed only with keystore secret | Gradle/export verification + APK manifest check |
| **iOS** | Xcode export project | `macos-latest` | **No fake signed IPA** — unsigned archive/Xcode project only unless Apple cert + provisioning profile secrets exist | `xcodebuild` check when provisioned |

### Chrono (`apps/chrono`)
| Platform | Artifact | CI Runner | Signing Status | Verification Method |
|---|---|---|---|---|
| **Web (WASM/JS)** | Static web bundle | `ubuntu-latest` / Local | N/A | `flutter test` + Chrome headless/Playwright UI smoke |
| **Linux x64** | Desktop bundle + `libchrono_core.so` | `ubuntu-latest` | N/A | `cargo test` + `flutter test` + Xvfb launch check |
| **Windows x64** | Desktop zip + `chrono_core.dll` | `windows-latest` | Unsigned | `cargo test` + `flutter build windows` + launch smoke |
| **macOS** | `.app` zip + `libchrono_core.dylib` | `macos-latest` | Ad-hoc/unsigned unless Apple cert set | `cargo test` + `flutter build macos` |
| **Android** | `.apk` & `.aab` | `ubuntu-latest` | Debug/release per keystore secret | `flutter build apk/appbundle` + ABI/JNI `.so` check |
| **iOS** | Runner build | `macos-latest` | Gated on Apple provisioning secrets (never faked) | `flutter build ios --no-codesign` validation |

### TokenPilot (`apps/tokenpilot`)
| Platform | Artifact | CI Runner | Signing Status | Verification Method |
|---|---|---|---|---|
| **Antigravity / VS Code** | `.vsix` extension package | `ubuntu-latest` / Local | Marketplace-ready `.vsix` | `pnpm test`, `@vscode/test-electron`, Webview tests |
| **CLI + Core (Linux x64)** | `tokenpilot` binary + MCP server | `ubuntu-latest` | N/A | `cargo test` + CLI/MCP integration suite |
| **CLI + Core (Windows x64)** | `tokenpilot.exe` | `windows-latest` | Unsigned | `cargo test` + CLI smoke |
| **CLI + Core (macOS)** | `tokenpilot` (`arm64`/`x64`) | `macos-latest` | Ad-hoc unless Apple cert set | `cargo test` + CLI smoke |
