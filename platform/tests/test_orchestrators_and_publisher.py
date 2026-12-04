"""Unit and bare-git integration tests for orchestrators, publisher, and secret_scan."""

from __future__ import annotations

import hashlib
import importlib.util
import json
import subprocess
import sys
from pathlib import Path

import pytest

PLATFORM_DIR = Path(__file__).resolve().parents[1]
REPO_ROOT = PLATFORM_DIR.parent


def _load_module(name: str, path: Path):
    if name in sys.modules:
        return sys.modules[name]
    spec = importlib.util.spec_from_file_location(name, path)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod
    spec.loader.exec_module(mod)
    return mod


validator = _load_module("registry_validator", PLATFORM_DIR / "app-registry" / "validator.py")
build_orch = _load_module("build_orchestrator", PLATFORM_DIR / "build-orchestrator" / "build_orchestrator.py")
test_orch = _load_module("test_orchestrator", PLATFORM_DIR / "test-orchestrator" / "test_orchestrator.py")
publisher = _load_module("repository_publisher", PLATFORM_DIR / "repository-publisher" / "publisher.py")
secret_scan = _load_module("secret_scan", REPO_ROOT / "tooling" / "secret_scan.py")


def _make_mini_repo(tmp_path: Path, build_cmd: str = "python -c \"print('built')\"", test_cmd: str = "python -c \"print('ok')\"") -> tuple[Path, Path]:
    reg_path = tmp_path / "platform" / "app-registry" / "registry.json"
    reg_path.parent.mkdir(parents=True)
    app_dir = tmp_path / "apps" / "demo-app"
    app_dir.mkdir(parents=True)
    (app_dir / "VERSION").write_text("1.2.3\n", encoding="utf-8")

    reg = {
        "schema_version": "1.0.0",
        "monorepo": {"name": "universal-apps", "default_branch": "main"},
        "apps": [
            {
                "id": "demo-app",
                "name": "Demo App",
                "path": "apps/demo-app",
                "standalone_repo": "demo-app",
                "stack": "generic",
                "version_file": "apps/demo-app/VERSION",
                "platforms": ["linux", "windows"],
                "commands": {
                    "test": test_cmd,
                    "build": build_cmd,
                    "lint": test_cmd,
                    "security": test_cmd,
                },
                "enabled": True,
            },
            {
                "id": "disabled-app",
                "name": "Disabled App",
                "path": "apps/disabled-app",
                "standalone_repo": "disabled-app",
                "stack": "generic",
                "version_file": "apps/disabled-app/VERSION",
                "platforms": ["linux"],
                "commands": {"test": test_cmd, "build": build_cmd, "lint": test_cmd},
                "enabled": False,
            },
        ],
    }
    reg_path.write_text(json.dumps(reg, indent=2), encoding="utf-8")
    return tmp_path, reg_path


def test_build_orchestrator_plan_execute_and_artifacts(tmp_path: Path, capsys, monkeypatch) -> None:
    root, reg_path = _make_mini_repo(tmp_path, build_cmd="uv --version", test_cmd="uv --version")

    plan = build_orch.run_build_plan(root, reg_path, app_filter="demo-app", platforms_filter=["linux"], execute=False)
    assert plan["ok"] is True
    assert len(plan["targets"]) == 1
    assert build_orch.run_build_plan(root, reg_path, app_filter="missing-app", execute=False)["targets"] == []
    assert plan["targets"][0]["version"] == "1.2.3"
    assert plan["targets"][0]["platforms"] == ["linux"]
    assert plan["targets"][0]["status"] == "planned"

    exec_ok = build_orch.run_build_plan(root, reg_path, app_filter="all", execute=True)
    assert exec_ok["ok"] is True
    assert exec_ok["targets"][0]["status"] == "passed"

    _, bad_reg = _make_mini_repo(tmp_path / "fail_case", build_cmd="uv --nonexistent-flag-xyz")
    exec_fail = build_orch.run_build_plan(tmp_path / "fail_case", bad_reg, execute=True)
    assert exec_fail["ok"] is False
    assert exec_fail["targets"][0]["status"] == "failed"

    art_dir = tmp_path / "artifacts" / "demo-app-linux"
    art_dir.mkdir(parents=True)
    (art_dir / "demo.bin").write_bytes(b"binary-payload")
    mpath, spath = build_orch.write_artifact_metadata(art_dir, "demo-app", "1.2.3", "linux", "abc1234", "release")
    manifest = json.loads(mpath.read_text(encoding="utf-8"))
    assert manifest["signing_status"] == "unsigned"
    sums_text = spath.read_text(encoding="utf-8")
    expected_bin_hash = hashlib.sha256(b"binary-payload").hexdigest()
    assert f"{expected_bin_hash}  demo.bin" in sums_text

    fake_file = root / "platform" / "build-orchestrator" / "build_orchestrator.py"
    fake_file.parent.mkdir(parents=True, exist_ok=True)
    monkeypatch.setattr(build_orch, "__file__", str(fake_file))
    assert build_orch.main(["--app", "demo-app", "--platforms", "linux"]) == 0
    assert json.loads(capsys.readouterr().out)["ok"] is True


def test_test_orchestrator_plan_execute_and_cli(tmp_path: Path, capsys, monkeypatch) -> None:
    root, reg_path = _make_mini_repo(tmp_path, build_cmd="uv --version", test_cmd="uv --version")
    planned = test_orch.run_checks(root, reg_path, execute=False)
    assert planned["ok"] is True
    assert [s["stage"] for s in planned["reports"][0]["stages"]] == ["test", "lint", "security"]

    passed = test_orch.run_checks(root, reg_path, app_filter="demo-app", stages=["test"], execute=True)
    assert passed["ok"] is True
    assert passed["reports"][0]["stages"][0]["status"] == "passed"
    skipped_stage = test_orch.run_checks(root, reg_path, app_filter="missing-app", stages=["test"], execute=False)
    assert skipped_stage["reports"] == []

    _, bad_reg = _make_mini_repo(tmp_path / "bad_test", test_cmd="uv --nonexistent-flag-xyz")
    failed = test_orch.run_checks(tmp_path / "bad_test", bad_reg, stages=["test"], execute=True)
    assert failed["ok"] is False
    assert failed["reports"][0]["stages"][0]["status"] == "failed"

    fake_file = root / "platform" / "test-orchestrator" / "test_orchestrator.py"
    fake_file.parent.mkdir(parents=True, exist_ok=True)
    monkeypatch.setattr(test_orch, "__file__", str(fake_file))
    assert test_orch.main(["--app", "demo-app", "--stages", "test", "--execute"]) == 0
    assert json.loads(capsys.readouterr().out)["ok"] is True


def test_repository_publisher_real_bare_git_subtree(tmp_path: Path) -> None:
    mono = tmp_path / "mono"
    bare = tmp_path / "demo-app.git"
    mono.mkdir()
    subprocess.run(["git", "init", "-b", "main"], cwd=mono, check=True, capture_output=True)
    subprocess.run(["git", "config", "user.name", "Test User"], cwd=mono, check=True)
    subprocess.run(["git", "config", "user.email", "test@example.com"], cwd=mono, check=True)
    subprocess.run(["git", "init", "--bare", "-b", "main", str(bare)], check=True, capture_output=True)

    _, reg_path = _make_mini_repo(mono)
    (mono / "README.md").write_text("# Mono\n", encoding="utf-8")
    subprocess.run(["git", "add", "README.md"], cwd=mono, check=True)
    subprocess.run(["git", "commit", "-m", "root init"], cwd=mono, check=True, capture_output=True)

    # App dir not committed yet -> skipped-empty
    empty_res = publisher.publish_selected(
        mono, reg_path, app_filter="demo-app", remote_overrides={"demo-app": str(bare)}, dry_run=True
    )
    assert empty_res["results"][0]["status"] == "skipped-empty"

    # Commit app files
    (mono / "apps" / "demo-app" / "main.txt").write_text("v1\n", encoding="utf-8")
    subprocess.run(["git", "add", "apps/demo-app"], cwd=mono, check=True)
    subprocess.run(["git", "commit", "-m", "feat(demo-app): initial"], cwd=mono, check=True, capture_output=True)

    dry = publisher.publish_selected(
        mono, reg_path, app_filter="demo-app", remote_overrides={"demo-app": str(bare)}, dry_run=True
    )
    assert dry["results"][0]["status"] == "dry-run-ready"

    live1 = publisher.publish_selected(
        mono, reg_path, app_filter="demo-app", remote_overrides={"demo-app": str(bare)}, dry_run=False
    )
    assert live1["results"][0]["status"] == "published"

    # Verify standalone repo contents at root (no apps/demo-app prefix)
    tree_list = subprocess.run(["git", "ls-tree", "--name-only", "main"], cwd=bare, text=True, capture_output=True, check=True)
    assert "main.txt" in tree_list.stdout.splitlines()
    assert "VERSION" in tree_list.stdout.splitlines()

    # Re-run with no changes -> anti-loop skip!
    noop = publisher.publish_selected(
        mono, reg_path, app_filter="demo-app", remote_overrides={"demo-app": str(bare)}, dry_run=False
    )
    assert noop["results"][0]["status"] == "skipped-unchanged"

    # Second commit in monorepo -> fast-forward incremental subtree push
    (mono / "apps" / "demo-app" / "main.txt").write_text("v2\n", encoding="utf-8")
    subprocess.run(["git", "add", "apps/demo-app"], cwd=mono, check=True)
    subprocess.run(["git", "commit", "-m", "feat(demo-app): update v2"], cwd=mono, check=True, capture_output=True)

    live2 = publisher.publish_selected(
        mono, reg_path, app_filter="demo-app", remote_overrides={"demo-app": str(bare)}, dry_run=False
    )
    assert live2["results"][0]["status"] == "published"
    log_out = subprocess.run(["git", "log", "--oneline", "main"], cwd=bare, text=True, capture_output=True, check=True)
    assert "update v2" in log_out.stdout

    # Missing owner without remote override raises ValueError
    with pytest.raises(ValueError, match="Missing --owner"):
        publisher.publish_selected(mono, reg_path, app_filter="demo-app")


def test_publisher_cli_and_edge_cases(tmp_path: Path, capsys, monkeypatch) -> None:
    root, reg_path = _make_mini_repo(tmp_path)
    assert build_orch.read_app_version(root, "apps/missing/VERSION") == "0.0.0-dev"

    fake_pub = root / "platform" / "repository-publisher" / "publisher.py"
    fake_pub.parent.mkdir(parents=True, exist_ok=True)
    monkeypatch.setattr(publisher, "__file__", str(fake_pub))
    monkeypatch.setattr(publisher, "get_local_tree_sha", lambda _r, _p: "deadbeef")
    monkeypatch.setattr(publisher, "get_remote_tree_sha", lambda _r, _u, _b, _a: "deadbeef")
    assert publisher.main(["--app", "demo-app", "--owner", "dayashimoga"]) == 0
    cli_out = json.loads(capsys.readouterr().out)
    assert cli_out["dry_run"] is True
    assert cli_out["results"][0]["remote"] == "https://github.com/dayashimoga/demo-app.git"
    assert cli_out["results"][0]["status"] == "skipped-unchanged"


def test_secret_scanner(tmp_path: Path, capsys) -> None:
    assert secret_scan.scan_directory(tmp_path / "nonexistent") == []
    clean_dir = tmp_path / "clean"
    (clean_dir / "node_modules").mkdir(parents=True)
    (clean_dir / "node_modules" / ".env").write_text("IGNORED=1\n", encoding="utf-8")
    (clean_dir / "subdir").mkdir(exist_ok=True)
    (clean_dir / "ok.txt").write_text("hello world\n", encoding="utf-8")
    assert secret_scan.main(["--path", str(clean_dir)]) == 0
    assert json.loads(capsys.readouterr().out)["ok"] is True

    dirty_dir = tmp_path / "dirty"
    dirty_dir.mkdir()
    (dirty_dir / ".env").write_text("FOO=bar\n", encoding="utf-8")
    (dirty_dir / "leak.py").write_text("TOKEN = '" + "ghp_" + "1234567890abcdefghij123456'\n", encoding="utf-8")
    assert secret_scan.main(["--path", str(dirty_dir)]) == 1
    report = json.loads(capsys.readouterr().out)
    assert report["ok"] is False
    rules = {f["rule"] for f in report["findings"]}
    assert "forbidden_credential_file" in rules
    assert "github_token" in rules
