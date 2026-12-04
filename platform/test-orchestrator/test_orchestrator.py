"""Registry-driven test, lint, and security gate orchestrator."""

from __future__ import annotations

import argparse
import importlib.util
import json
import subprocess
import sys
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


def run_checks(
    repo_root: Path,
    registry_path: Path,
    app_filter: str = "all",
    stages: list[str] | None = None,
    execute: bool = False,
) -> dict[str, Any]:
    """Plan or execute test/lint/security commands for selected registered apps."""
    validator = _load_validator()
    data = validator.load_registry(registry_path)
    validator.validate_registry(data)

    wanted_stages = stages or ["test", "lint", "security"]
    requested = None if app_filter == "all" else {a.strip() for a in app_filter.split(",") if a.strip()}

    reports: list[dict[str, Any]] = []
    all_ok = True
    for app in data["apps"]:
        if not app["enabled"]:
            continue
        if requested is not None and app["id"] not in requested:
            continue
        app_dir = repo_root / app["path"]
        stage_results: list[dict[str, Any]] = []
        for stage in wanted_stages:
            cmd = app["commands"].get(stage)
            if not cmd:
                continue
            item: dict[str, Any] = {"stage": stage, "command": cmd, "status": "planned"}
            if execute:
                proc = subprocess.run(cmd, cwd=app_dir, shell=True, text=True, capture_output=True)
                item["returncode"] = proc.returncode
                item["status"] = "passed" if proc.returncode == 0 else "failed"
                if proc.returncode != 0:
                    item["output_tail"] = (proc.stdout + "\n" + proc.stderr)[-500:]
                    all_ok = False
            stage_results.append(item)
        reports.append({"id": app["id"], "stages": stage_results})

    return {"ok": all_ok, "execute": execute, "reports": reports}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Registry-driven test orchestrator.")
    parser.add_argument("--app", default="all")
    parser.add_argument("--stages", nargs="+", choices=["test", "lint", "security"], default=["test", "lint", "security"])
    parser.add_argument("--execute", action="store_true")
    args = parser.parse_args(argv)

    repo_root = Path(__file__).resolve().parents[2]
    reg_path = repo_root / "platform" / "app-registry" / "registry.json"
    summary = run_checks(repo_root, reg_path, args.app, args.stages, args.execute)
    print(json.dumps(summary, indent=2))
    return 0 if summary["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
