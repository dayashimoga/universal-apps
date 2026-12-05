"""Configuration-driven application scaffolder for universal-apps."""

from __future__ import annotations

import argparse
import importlib.util
import json
import shutil
import sys
from pathlib import Path
from typing import Any


def _load_validator():
    if "registry_validator" in sys.modules:
        return sys.modules["registry_validator"]
    validator_path = Path(__file__).resolve().parents[1] / "app-registry" / "validator.py"
    spec = importlib.util.spec_from_file_location("registry_validator", validator_path)
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    sys.modules["registry_validator"] = module
    spec.loader.exec_module(module)
    return module


STACK_COMMANDS: dict[str, dict[str, str]] = {
    "generic": {"test": "uv run pytest", "build": "echo build", "lint": "echo lint"},
    "python-uv": {"test": "uv run pytest", "build": "uv build", "lint": "uv run ruff check ."},
    "rust-cli": {"test": "cargo test", "build": "cargo build --release", "lint": "cargo clippy -- -D warnings"},
    "ts-node": {"test": "pnpm test", "build": "pnpm build", "lint": "pnpm lint"},
    "godot-gdscript": {
        "test": "godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit",
        "build": "godot --headless --path . --export-release",
        "lint": "gdlint src/ tests/",
    },
    "flutter-rust": {
        "test": "cargo test --manifest-path rust/Cargo.toml && flutter test",
        "build": "flutter build",
        "lint": "flutter analyze",
    },
    "ts-svelte-rust": {
        "test": "cargo test --manifest-path crates/Cargo.toml && pnpm test",
        "build": "cargo build --release --manifest-path crates/Cargo.toml && pnpm build",
        "lint": "pnpm lint",
    },
}


def _standalone_ci_workflow(app_id: str, name: str, stack: str) -> str:
    cmds = STACK_COMMANDS.get(stack, STACK_COMMANDS["generic"])
    return (
        f"name: {name} Standalone CI\n\n"
        "on:\n"
        "  push:\n"
        "    branches: [main]\n"
        "  pull_request:\n"
        "  workflow_dispatch:\n\n"
        "permissions:\n"
        "  contents: read\n\n"
        "concurrency:\n"
        f"  group: ci-{app_id}-standalone-${{{{ github.ref }}}}\n"
        "  cancel-in-progress: ${{ github.event_name == 'pull_request' }}\n\n"
        "jobs:\n"
        "  verify:\n"
        "    runs-on: ubuntu-latest\n"
        "    steps:\n"
        "      - uses: actions/checkout@v4\n"
        "      - name: Lint & Test\n"
        "        run: |\n"
        f"          {cmds['lint']}\n"
        f"          {cmds['test']}\n"
    )


def scaffold_app(
    repo_root: Path,
    registry_path: Path,
    app_id: str,
    name: str,
    stack: str,
    platforms: list[str],
    standalone_repo: str | None = None,
    description: str = "",
) -> dict[str, Any]:
    """Create an isolated app directory under apps/<app_id> and register it."""
    validator = _load_validator()
    data = validator.load_registry(registry_path)

    entry: dict[str, Any] = {
        "id": app_id,
        "name": name,
        "description": description or f"{name} standalone application.",
        "path": f"apps/{app_id}",
        "standalone_repo": standalone_repo or app_id,
        "stack": stack,
        "version_file": f"apps/{app_id}/VERSION",
        "platforms": platforms,
        "commands": dict(STACK_COMMANDS.get(stack, STACK_COMMANDS["generic"])),
        "enabled": True,
    }

    updated = json.loads(json.dumps(data))
    updated["apps"].append(entry)
    validator.validate_registry(updated)

    app_dir = repo_root / "apps" / app_id
    if app_dir.exists() and any(app_dir.iterdir()):
        raise validator.RegistryValidationError(f"App directory already non-empty: {app_dir}")

    try:
        (app_dir / "docs").mkdir(parents=True, exist_ok=True)
        (app_dir / "tests").mkdir(parents=True, exist_ok=True)
        (app_dir / ".github" / "workflows").mkdir(parents=True, exist_ok=True)
        (app_dir / "VERSION").write_text("0.1.0\n", encoding="utf-8")
        (app_dir / "README.md").write_text(f"# {name}\n\n{entry['description']}\n", encoding="utf-8")
        (app_dir / "CHANGELOG.md").write_text("# Changelog\n\n## [0.1.0]\n- Initial scaffold.\n", encoding="utf-8")
        (app_dir / "docs" / "README.md").write_text(f"# {name} Documentation\n", encoding="utf-8")
        (app_dir / "tests" / "README.md").write_text(f"# {name} Test Suite\n", encoding="utf-8")
        (app_dir / ".github" / "workflows" / "ci.yml").write_text(
            _standalone_ci_workflow(app_id, name, stack), encoding="utf-8"
        )
        registry_path.write_text(json.dumps(updated, indent=2) + "\n", encoding="utf-8")
    except Exception:
        shutil.rmtree(app_dir, ignore_errors=True)
        raise

    return entry


def remove_app(repo_root: Path, registry_path: Path, app_id: str) -> bool:
    """Remove an app from registry.json and delete apps/<app_id>/ if present."""
    validator = _load_validator()
    data = validator.load_registry(registry_path)
    before = len(data["apps"])
    data["apps"] = [a for a in data["apps"] if a["id"] != app_id]
    if len(data["apps"]) == before:
        return False
    validator.validate_registry(data)
    registry_path.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    app_dir = repo_root / "apps" / app_id
    if app_dir.exists():
        shutil.rmtree(app_dir)
    return True


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Scaffold or remove a registered app.")
    sub = parser.add_subparsers(dest="action", required=True)

    create_p = sub.add_parser("create")
    create_p.add_argument("--id", required=True)
    create_p.add_argument("--name", required=True)
    create_p.add_argument("--stack", required=True, choices=sorted(STACK_COMMANDS.keys()))
    create_p.add_argument("--platforms", nargs="+", required=True)
    create_p.add_argument("--repo", default=None)
    create_p.add_argument("--description", default="")

    rm_p = sub.add_parser("remove")
    rm_p.add_argument("--id", required=True)

    args = parser.parse_args(argv)
    repo_root = Path(__file__).resolve().parents[2]
    reg_path = repo_root / "platform" / "app-registry" / "registry.json"

    if args.action == "create":
        entry = scaffold_app(repo_root, reg_path, args.id, args.name, args.stack, args.platforms, args.repo, args.description)
        print(json.dumps({"created": entry["id"], "path": entry["path"]}))
        return 0

    removed = remove_app(repo_root, reg_path, args.id)
    print(json.dumps({"removed": args.id, "found": removed}))
    return 0 if removed else 1


if __name__ == "__main__":
    raise SystemExit(main())
