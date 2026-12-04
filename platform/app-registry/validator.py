"""Configuration-driven application registry validator and change detector."""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path
from typing import Any

VALID_STACKS = frozenset(
    {"godot-gdscript", "flutter-rust", "ts-svelte-rust", "rust-cli", "ts-node", "python-uv", "generic"}
)
VALID_PLATFORMS = frozenset(
    {"windows", "linux", "macos", "android", "ios", "web", "vscode-extension"}
)
ID_RE = re.compile(r"^[a-z][a-z0-9-]{1,31}$")
REPO_RE = re.compile(r"^[a-z][a-z0-9-]{1,63}$")
SEMVER_RE = re.compile(r"^\d+\.\d+\.\d+$")
SHARED_CI_PREFIXES = ("platform/", ".github/workflows/", "engineering/")


class RegistryValidationError(ValueError):
    """Raised when registry.json violates schema or isolation invariants."""


def load_registry(registry_path: Path) -> dict[str, Any]:
    """Load and parse a registry.json file."""
    if not registry_path.is_file():
        raise RegistryValidationError(f"Registry file not found: {registry_path}")
    try:
        data = json.loads(registry_path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        raise RegistryValidationError(f"Invalid JSON in {registry_path}: {exc}") from exc
    if not isinstance(data, dict):
        raise RegistryValidationError("Registry root must be a JSON object.")
    return data


def _validate_app_entry(app: Any, seen_ids: set[str], seen_paths: set[str], seen_repos: set[str]) -> None:
    if not isinstance(app, dict):
        raise RegistryValidationError("Each app entry must be an object.")
    required = {"id", "name", "path", "standalone_repo", "stack", "version_file", "platforms", "commands", "enabled"}
    missing = required - app.keys()
    if missing:
        raise RegistryValidationError(f"App entry missing required fields: {sorted(missing)}")

    app_id = app["id"]
    if not isinstance(app_id, str) or not ID_RE.match(app_id):
        raise RegistryValidationError(f"Invalid app id: {app_id!r}")
    if app_id in seen_ids:
        raise RegistryValidationError(f"Duplicate app id: {app_id}")
    seen_ids.add(app_id)

    path = app["path"]
    expected_path = f"apps/{app_id}"
    if path != expected_path:
        raise RegistryValidationError(f"App {app_id} path must be {expected_path!r}, got {path!r}")
    if path in seen_paths:
        raise RegistryValidationError(f"Duplicate app path: {path}")
    seen_paths.add(path)

    repo = app["standalone_repo"]
    if not isinstance(repo, str) or not REPO_RE.match(repo):
        raise RegistryValidationError(f"Invalid standalone_repo for {app_id}: {repo!r}")
    if repo in seen_repos:
        raise RegistryValidationError(f"Duplicate standalone_repo: {repo}")
    seen_repos.add(repo)

    if app["stack"] not in VALID_STACKS:
        raise RegistryValidationError(f"Unsupported stack for {app_id}: {app['stack']!r}")

    version_file = app["version_file"]
    if not isinstance(version_file, str) or not version_file.startswith(f"{path}/"):
        raise RegistryValidationError(f"version_file for {app_id} must reside inside {path}/")

    platforms = app["platforms"]
    if not isinstance(platforms, list) or not platforms:
        raise RegistryValidationError(f"App {app_id} must declare at least one platform.")
    invalid_platforms = set(platforms) - VALID_PLATFORMS
    if invalid_platforms:
        raise RegistryValidationError(f"Invalid platforms for {app_id}: {sorted(invalid_platforms)}")
    if len(set(platforms)) != len(platforms):
        raise RegistryValidationError(f"Duplicate platforms declared for {app_id}")

    commands = app["commands"]
    if not isinstance(commands, dict) or not {"test", "build", "lint"}.issubset(commands.keys()):
        raise RegistryValidationError(f"App {app_id} commands must include test, build, and lint.")
    for key in ("test", "build", "lint"):
        if not isinstance(commands[key], str) or not commands[key].strip():
            raise RegistryValidationError(f"App {app_id} command {key!r} must be a non-empty string.")

    if not isinstance(app["enabled"], bool):
        raise RegistryValidationError(f"App {app_id} field 'enabled' must be boolean.")


def validate_registry(data: dict[str, Any], repo_root: Path | None = None, check_dirs: bool = False) -> list[str]:
    """Validate registry structure and isolation rules; return enabled app IDs."""
    for field in ("schema_version", "monorepo", "apps"):
        if field not in data:
            raise RegistryValidationError(f"Missing top-level field: {field}")
    if not isinstance(data["schema_version"], str) or not SEMVER_RE.match(data["schema_version"]):
        raise RegistryValidationError("schema_version must follow MAJOR.MINOR.PATCH")

    monorepo = data["monorepo"]
    if not isinstance(monorepo, dict) or not monorepo.get("name") or not monorepo.get("default_branch"):
        raise RegistryValidationError("monorepo must declare non-empty name and default_branch")

    apps = data["apps"]
    if not isinstance(apps, list) or not apps:
        raise RegistryValidationError("apps must be a non-empty list")

    seen_ids: set[str] = set()
    seen_paths: set[str] = set()
    seen_repos: set[str] = set()
    enabled_ids: list[str] = []

    for app in apps:
        _validate_app_entry(app, seen_ids, seen_paths, seen_repos)
        if check_dirs and repo_root is not None:
            app_dir = repo_root / app["path"]
            if not app_dir.is_dir():
                raise RegistryValidationError(f"App directory missing on disk: {app_dir}")
        if app["enabled"]:
            enabled_ids.append(app["id"])

    return enabled_ids


def detect_affected_apps(data: dict[str, Any], changed_files: list[str]) -> list[str]:
    """Return sorted enabled app IDs affected by changed_files."""
    validate_registry(data)
    enabled_apps = [app for app in data["apps"] if app["enabled"]]
    normalized = [p.replace("\\", "/").lstrip("./") for p in changed_files if p.strip()]

    if any(p.startswith(SHARED_CI_PREFIXES) for p in normalized):
        return sorted(app["id"] for app in enabled_apps)

    affected: set[str] = set()
    for app in enabled_apps:
        prefix = app["path"].rstrip("/") + "/"
        if any(p.startswith(prefix) or p == app["path"] for p in normalized):
            affected.add(app["id"])
    return sorted(affected)


def main(argv: list[str] | None = None) -> int:
    args = argv if argv is not None else sys.argv[1:]
    repo_root = Path(__file__).resolve().parents[2]
    if "--detect" in args:
        idx = args.index("--detect")
        changed = args[idx + 1 :]
        reg_path = repo_root / "platform" / "app-registry" / "registry.json"
        data = load_registry(reg_path)
        affected = detect_affected_apps(data, changed)
        print(json.dumps({"affected": affected, "has_changes": len(affected) > 0}))
        return 0
    registry_path = Path(args[0]) if args and not args[0].startswith("--") else repo_root / "platform" / "app-registry" / "registry.json"
    data = load_registry(registry_path)
    enabled = validate_registry(data, repo_root=repo_root, check_dirs="--check-dirs" in args)
    print(json.dumps({"valid": True, "enabled_apps": enabled, "count": len(enabled)}))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
