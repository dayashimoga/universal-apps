"""Loop-safe, history-preserving standalone Git repository publisher."""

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


def _git(repo_root: Path, *args: str, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args],
        cwd=repo_root,
        text=True,
        capture_output=True,
        check=check,
    )


def get_local_tree_sha(repo_root: Path, app_path: str) -> str | None:
    """Return the Git tree SHA for HEAD:<app_path>, or None if no tracked files exist."""
    proc = _git(repo_root, "rev-parse", "--verify", f"HEAD:{app_path}", check=False)
    if proc.returncode != 0:
        return None
    return proc.stdout.strip()


def get_remote_tree_sha(repo_root: Path, remote_url: str, branch: str, app_id: str) -> str | None:
    """Fetch remote branch into a temporary ref and return its tree SHA, or None if branch absent."""
    temp_ref = f"refs/publish_probe/{app_id}"
    try:
        fetch = _git(repo_root, "fetch", "--no-tags", remote_url, f"refs/heads/{branch}:{temp_ref}", check=False)
        if fetch.returncode != 0:
            return None
        tree = _git(repo_root, "rev-parse", "--verify", f"{temp_ref}^{{tree}}", check=False)
        return tree.stdout.strip() if tree.returncode == 0 else None
    finally:
        _git(repo_root, "update-ref", "-d", temp_ref, check=False)


def publish_app(
    repo_root: Path,
    app: dict[str, Any],
    remote_url: str,
    branch: str = "main",
    dry_run: bool = True,
) -> dict[str, Any]:
    """Publish apps/<id> via git subtree split to remote_url, skipping unchanged trees."""
    app_id = app["id"]
    app_path = app["path"]
    local_tree = get_local_tree_sha(repo_root, app_path)
    if not local_tree:
        return {"id": app_id, "remote": remote_url, "status": "skipped-empty"}

    remote_tree = get_remote_tree_sha(repo_root, remote_url, branch, app_id)
    if remote_tree == local_tree:
        return {
            "id": app_id,
            "remote": remote_url,
            "tree_sha": local_tree,
            "status": "skipped-unchanged",
        }

    split_proc = _git(repo_root, "subtree", "split", f"--prefix={app_path}", "HEAD", check=True)
    split_sha = split_proc.stdout.strip().splitlines()[-1]

    if dry_run:
        return {
            "id": app_id,
            "remote": remote_url,
            "tree_sha": local_tree,
            "remote_tree_sha": remote_tree,
            "split_sha": split_sha,
            "status": "dry-run-ready",
        }

    _git(repo_root, "push", remote_url, f"{split_sha}:refs/heads/{branch}", check=True)
    return {
        "id": app_id,
        "remote": remote_url,
        "tree_sha": local_tree,
        "split_sha": split_sha,
        "status": "published",
    }


def publish_selected(
    repo_root: Path,
    registry_path: Path,
    app_filter: str = "all",
    owner: str | None = None,
    remote_overrides: dict[str, str] | None = None,
    branch: str = "main",
    dry_run: bool = True,
) -> dict[str, Any]:
    """Publish all or selected enabled apps from registry.json."""
    validator = _load_validator()
    data = validator.load_registry(registry_path)
    validator.validate_registry(data)

    requested = None if app_filter == "all" else {a.strip() for a in app_filter.split(",") if a.strip()}
    overrides = remote_overrides or {}
    results: list[dict[str, Any]] = []

    for app in data["apps"]:
        if not app["enabled"]:
            continue
        if requested is not None and app["id"] not in requested:
            continue
        remote_url = overrides.get(app["id"])
        if not remote_url:
            if not owner:
                raise ValueError(f"Missing --owner or remote override for {app['id']}")
            remote_url = f"https://github.com/{owner}/{app['standalone_repo']}.git"
        results.append(publish_app(repo_root, app, remote_url, branch=branch, dry_run=dry_run))

    return {"dry_run": dry_run, "results": results}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Safe subtree standalone repository publisher.")
    parser.add_argument("--app", default="all")
    parser.add_argument("--owner", default=None)
    parser.add_argument("--branch", default="main")
    parser.add_argument("--execute", action="store_true", help="Actually push to remotes (default is dry-run).")
    args = parser.parse_args(argv)

    repo_root = Path(__file__).resolve().parents[2]
    reg_path = repo_root / "platform" / "app-registry" / "registry.json"
    summary = publish_selected(
        repo_root=repo_root,
        registry_path=reg_path,
        app_filter=args.app,
        owner=args.owner,
        branch=args.branch,
        dry_run=not args.execute,
    )
    print(json.dumps(summary, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
