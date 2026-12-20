"""Unit and integration tests for platform app-registry and app-scaffolder."""

from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

import pytest

PLATFORM_DIR = Path(__file__).resolve().parents[1]
REPO_ROOT = PLATFORM_DIR.parent


def _load_module(name: str, rel_path: str):
    if name in sys.modules:
        return sys.modules[name]
    path = PLATFORM_DIR / rel_path
    spec = importlib.util.spec_from_file_location(name, path)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod
    spec.loader.exec_module(mod)
    return mod


validator = _load_module("registry_validator", "app-registry/validator.py")
scaffolder = _load_module("app_scaffolder", "app-scaffolder/scaffolder.py")


def test_real_registry_is_valid() -> None:
    reg_path = PLATFORM_DIR / "app-registry" / "registry.json"
    data = validator.load_registry(reg_path)
    enabled = validator.validate_registry(data, repo_root=REPO_ROOT, check_dirs=True)
    assert enabled == ["road-rush", "chrono", "tokenpilot", "aether-drift", "circuit-breaker", "orbital-foundry"]


def test_load_registry_errors(tmp_path: Path) -> None:
    with pytest.raises(validator.RegistryValidationError, match="not found"):
        validator.load_registry(tmp_path / "missing.json")
    bad = tmp_path / "bad.json"
    bad.write_text("{not json", encoding="utf-8")
    with pytest.raises(validator.RegistryValidationError, match="Invalid JSON"):
        validator.load_registry(bad)
    arr = tmp_path / "arr.json"
    arr.write_text("[]", encoding="utf-8")
    with pytest.raises(validator.RegistryValidationError, match="JSON object"):
        validator.load_registry(arr)


def test_validation_rejects_invalid_structures(tmp_path: Path) -> None:
    base = validator.load_registry(PLATFORM_DIR / "app-registry" / "registry.json")

    for missing_key in ("schema_version", "monorepo", "apps"):
        d = json.loads(json.dumps(base))
        del d[missing_key]
        with pytest.raises(validator.RegistryValidationError, match="Missing top-level"):
            validator.validate_registry(d)

    bad_ver = json.loads(json.dumps(base))
    bad_ver["schema_version"] = "v1"
    with pytest.raises(validator.RegistryValidationError, match="MAJOR.MINOR.PATCH"):
        validator.validate_registry(bad_ver)

    bad_mono = json.loads(json.dumps(base))
    bad_mono["monorepo"] = {}
    with pytest.raises(validator.RegistryValidationError, match="non-empty name"):
        validator.validate_registry(bad_mono)

    empty_apps = json.loads(json.dumps(base))
    empty_apps["apps"] = []
    with pytest.raises(validator.RegistryValidationError, match="non-empty list"):
        validator.validate_registry(empty_apps)

    non_obj = json.loads(json.dumps(base))
    non_obj["apps"] = ["bad"]
    with pytest.raises(validator.RegistryValidationError, match="must be an object"):
        validator.validate_registry(non_obj)

    missing_fields = json.loads(json.dumps(base))
    del missing_fields["apps"][0]["commands"]
    with pytest.raises(validator.RegistryValidationError, match="missing required fields"):
        validator.validate_registry(missing_fields)

    bad_id = json.loads(json.dumps(base))
    bad_id["apps"][0]["id"] = "Bad_ID"
    with pytest.raises(validator.RegistryValidationError, match="Invalid app id"):
        validator.validate_registry(bad_id)

    dup_id = json.loads(json.dumps(base))
    dup_id["apps"].append(json.loads(json.dumps(base["apps"][0])))
    with pytest.raises(validator.RegistryValidationError, match="Duplicate app id"):
        validator.validate_registry(dup_id)

    bad_path = json.loads(json.dumps(base))
    bad_path["apps"][0]["path"] = "apps/other"
    with pytest.raises(validator.RegistryValidationError, match="path must be"):
        validator.validate_registry(bad_path)

    bad_repo = json.loads(json.dumps(base))
    bad_repo["apps"][0]["standalone_repo"] = "INVALID!"
    with pytest.raises(validator.RegistryValidationError, match="Invalid standalone_repo"):
        validator.validate_registry(bad_repo)

    dup_repo = json.loads(json.dumps(base))
    dup_repo["apps"][1]["standalone_repo"] = dup_repo["apps"][0]["standalone_repo"]
    with pytest.raises(validator.RegistryValidationError, match="Duplicate standalone_repo"):
        validator.validate_registry(dup_repo)

    bad_stack = json.loads(json.dumps(base))
    bad_stack["apps"][0]["stack"] = "cobol"
    with pytest.raises(validator.RegistryValidationError, match="Unsupported stack"):
        validator.validate_registry(bad_stack)

    bad_vfile = json.loads(json.dumps(base))
    bad_vfile["apps"][0]["version_file"] = "VERSION"
    with pytest.raises(validator.RegistryValidationError, match="must reside inside"):
        validator.validate_registry(bad_vfile)

    empty_plat = json.loads(json.dumps(base))
    empty_plat["apps"][0]["platforms"] = []
    with pytest.raises(validator.RegistryValidationError, match="at least one platform"):
        validator.validate_registry(empty_plat)

    bad_plat = json.loads(json.dumps(base))
    bad_plat["apps"][0]["platforms"] = ["atari"]
    with pytest.raises(validator.RegistryValidationError, match="Invalid platforms"):
        validator.validate_registry(bad_plat)

    dup_plat = json.loads(json.dumps(base))
    dup_plat["apps"][0]["platforms"] = ["linux", "linux"]
    with pytest.raises(validator.RegistryValidationError, match="Duplicate platforms"):
        validator.validate_registry(dup_plat)

    bad_cmds = json.loads(json.dumps(base))
    bad_cmds["apps"][0]["commands"] = {"test": "ok"}
    with pytest.raises(validator.RegistryValidationError, match="must include test, build, and lint"):
        validator.validate_registry(bad_cmds)

    blank_cmd = json.loads(json.dumps(base))
    blank_cmd["apps"][0]["commands"]["lint"] = "   "
    with pytest.raises(validator.RegistryValidationError, match="non-empty string"):
        validator.validate_registry(blank_cmd)

    bad_enabled = json.loads(json.dumps(base))
    bad_enabled["apps"][0]["enabled"] = "yes"
    with pytest.raises(validator.RegistryValidationError, match="must be boolean"):
        validator.validate_registry(bad_enabled)

    with pytest.raises(validator.RegistryValidationError, match="missing on disk"):
        validator.validate_registry(base, repo_root=tmp_path, check_dirs=True)


def test_detect_affected_apps() -> None:
    data = validator.load_registry(PLATFORM_DIR / "app-registry" / "registry.json")
    assert validator.detect_affected_apps(data, ["apps/chrono/lib/main.dart"]) == ["chrono"]
    assert validator.detect_affected_apps(data, ["apps/road-rush/src/car.gd", "apps/tokenpilot/README.md"]) == [
        "road-rush",
        "tokenpilot",
    ]
    assert validator.detect_affected_apps(data, ["platform/app-registry/registry.json"]) == [
        "aether-drift",
        "chrono",
        "circuit-breaker",
        "orbital-foundry",
        "road-rush",
        "tokenpilot",
    ]
    assert validator.detect_affected_apps(data, ["README.md"]) == []


def test_scaffold_and_remove_roundtrip(tmp_path: Path) -> None:
    reg_file = tmp_path / "platform" / "app-registry" / "registry.json"
    reg_file.parent.mkdir(parents=True)
    base = validator.load_registry(PLATFORM_DIR / "app-registry" / "registry.json")
    reg_file.write_text(json.dumps(base, indent=2), encoding="utf-8")
    for app in base["apps"]:
        (tmp_path / app["path"]).mkdir(parents=True)

    entry = scaffolder.scaffold_app(
        repo_root=tmp_path,
        registry_path=reg_file,
        app_id="demo-widget",
        name="Demo Widget",
        stack="python-uv",
        platforms=["linux", "windows"],
        description="Temporary test app.",
    )
    assert entry["id"] == "demo-widget"
    assert (tmp_path / "apps" / "demo-widget" / "VERSION").read_text(encoding="utf-8").strip() == "0.1.0"
    assert (tmp_path / "apps" / "demo-widget" / ".github" / "workflows" / "ci.yml").is_file()

    reloaded = validator.load_registry(reg_file)
    enabled = validator.validate_registry(reloaded, repo_root=tmp_path, check_dirs=True)
    assert "demo-widget" in enabled
    assert validator.detect_affected_apps(reloaded, ["apps/demo-widget/main.py"]) == ["demo-widget"]

    with pytest.raises(validator.RegistryValidationError, match="Duplicate app id"):
        scaffolder.scaffold_app(tmp_path, reg_file, "demo-widget", "Demo Widget", "generic", ["linux"])

    non_empty = tmp_path / "apps" / "occupied-app"
    non_empty.mkdir(parents=True)
    (non_empty / "existing.txt").write_text("keep", encoding="utf-8")
    with pytest.raises(validator.RegistryValidationError, match="already non-empty"):
        scaffolder.scaffold_app(tmp_path, reg_file, "occupied-app", "Occupied", "generic", ["linux"])

    assert scaffolder.remove_app(tmp_path, reg_file, "demo-widget") is True
    assert not (tmp_path / "apps" / "demo-widget").exists()
    assert scaffolder.remove_app(tmp_path, reg_file, "demo-widget") is False


def test_scaffolder_cli_and_validator_cli(tmp_path: Path, capsys, monkeypatch) -> None:
    reg_path = PLATFORM_DIR / "app-registry" / "registry.json"
    assert validator.main([str(reg_path), "--check-dirs"]) == 0
    out = json.loads(capsys.readouterr().out)
    assert out == {"valid": True, "enabled_apps": ["road-rush", "chrono", "tokenpilot", "aether-drift", "circuit-breaker", "orbital-foundry"], "count": 6}

    fake_root = tmp_path
    fake_scaffolder_file = fake_root / "platform" / "app-scaffolder" / "scaffolder.py"
    fake_scaffolder_file.parent.mkdir(parents=True)
    fake_reg = fake_root / "platform" / "app-registry" / "registry.json"
    fake_reg.parent.mkdir(parents=True)
    fake_reg.write_text(reg_path.read_text(encoding="utf-8"), encoding="utf-8")
    monkeypatch.setattr(scaffolder, "__file__", str(fake_scaffolder_file))

    assert scaffolder.main(["create", "--id", "cli-app", "--name", "CLI App", "--stack", "generic", "--platforms", "linux"]) == 0
    created_out = json.loads(capsys.readouterr().out)
    assert created_out == {"created": "cli-app", "path": "apps/cli-app"}
    assert (fake_root / "apps" / "cli-app" / "VERSION").is_file()

    assert scaffolder.main(["remove", "--id", "cli-app"]) == 0
    rm_out = json.loads(capsys.readouterr().out)
    assert rm_out == {"removed": "cli-app", "found": True}
    assert scaffolder.main(["remove", "--id", "cli-app"]) == 1
