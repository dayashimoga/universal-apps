"""Registry-driven build, manifest, and SHA256 checksum orchestrator."""

from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


def _load_validator():
    if "registry_validator" in sys.modules:
        return sys.modules["registry_validator"]
    vpath = Path(__file__).resolve().parents[1] / "app-registry" / "validator.py"
    spec = importlib.util.spec_from_file_location("registry_validator", vpath)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    sys.modules["registry_validator"] = mod
    spec.loader.exec_module(mod)
    return mod


def resolve_targets(
    data: dict[str, Any],
    app_filter: str = "all",
    platforms_filter: list[str] | None = None,
) -> list[dict[str, Any]]:
    """Resolve enabled apps and requested platforms from registry."""
    validator = _load_validator()
    validator.validate_registry(data)
    requested_ids = None if app_filter == "all" else {a.strip() for a in app_filter.split(",") if a.strip()}
    plat_set = set(platforms_filter) if platforms_filter else None

    plan: list[dict[str, Any]] = []
    for app in data["apps"]:
        if not app["enabled"]:
            continue
        if requested_ids is not None and app["id"] not in requested_ids:
            continue
        target_platforms = [p for p in app["platforms"] if plat_set is None or p in plat_set]
        if target_platforms:
            plan.append({**app, "target_platforms": target_platforms})
    return plan


def read_app_version(repo_root: Path, version_file: str) -> str:
    """Read SemVer string from app's VERSION file, falling back to 0.0.0-dev if absent."""
    vpath = repo_root / version_file
    if not vpath.is_file():
        return "0.0.0-dev"
    return vpath.read_text(encoding="utf-8").strip()


def write_artifact_metadata(
    artifact_dir: Path,
    app_id: str,
    version: str,
    platform: str,
    commit_sha: str,
    build_mode: str,
    signing_status: str = "unsigned",
) -> tuple[Path, Path]:
    """Write manifest.json and SHA256SUMS.txt for one isolated app/platform artifact dir."""
    artifact_dir.mkdir(parents=True, exist_ok=True)
    manifest = {
        "app": app_id,
        "version": version,
        "platform": platform,
        "commit_sha": commit_sha,
        "build_mode": build_mode,
        "signing_status": signing_status,
        "built_at_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }
    manifest_path = artifact_dir / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    lines: list[str] = []
    for item in sorted(artifact_dir.iterdir()):
        if item.is_file() and item.name != "SHA256SUMS.txt":
            digest = hashlib.sha256(item.read_bytes()).hexdigest()
            lines.append(f"{digest}  {item.name}")
    sums_path = artifact_dir / "SHA256SUMS.txt"
    sums_path.write_text("\n".join(lines) + ("\n" if lines else ""), encoding="utf-8")
    return manifest_path, sums_path


def run_build_plan(
    repo_root: Path,
    registry_path: Path,
    app_filter: str = "all",
    platforms_filter: list[str] | None = None,
    mode: str = "release",
    execute: bool = False,
) -> dict[str, Any]:
    """Compute (and optionally execute) per-app/per-platform builds."""
    validator = _load_validator()
    data = validator.load_registry(registry_path)
    targets = resolve_targets(data, app_filter=app_filter, platforms_filter=platforms_filter)

    results: list[dict[str, Any]] = []
    all_ok = True
    for app in targets:
        app_dir = repo_root / app["path"]
        version = read_app_version(repo_root, app["version_file"])
        cmd = app["commands"]["build"]
        entry_res: dict[str, Any] = {
            "id": app["id"],
            "version": version,
            "platforms": app["target_platforms"],
            "mode": mode,
            "command": cmd,
            "status": "planned",
        }
        if execute:
            proc = subprocess.run(cmd, cwd=app_dir, shell=True, text=True, capture_output=True)
            entry_res["returncode"] = proc.returncode
            entry_res["status"] = "passed" if proc.returncode == 0 else "failed"
            if proc.returncode != 0:
                entry_res["stderr_tail"] = proc.stderr[-500:]
                all_ok = False
        results.append(entry_res)

    return {"ok": all_ok, "execute": execute, "targets": results}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Registry-driven build orchestrator.")
    parser.add_argument("--app", default="all")
    parser.add_argument("--platforms", nargs="*", default=None)
    parser.add_argument("--mode", choices=["debug", "release"], default="release")
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args(argv)

    repo_root = Path(__file__).resolve().parents[2]
    reg_path = repo_root / "platform" / "app-registry" / "registry.json"
    summary = run_build_plan(repo_root, reg_path, args.app, args.platforms, args.mode, args.execute)
    print(json.dumps(summary, indent=2))
    return 0 if summary["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
