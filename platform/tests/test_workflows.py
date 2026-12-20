"""Validation tests for GitHub Actions workflows and registry CI detection."""

from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

import yaml

REPO_ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS_DIR = REPO_ROOT / ".github" / "workflows"


def _load_validator():
    if "registry_validator" in sys.modules:
        return sys.modules["registry_validator"]
    vpath = REPO_ROOT / "platform" / "app-registry" / "validator.py"
    spec = importlib.util.spec_from_file_location("registry_validator", vpath)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    sys.modules["registry_validator"] = mod
    spec.loader.exec_module(mod)
    return mod


def test_all_workflows_and_actions_valid_yaml_and_least_privilege() -> None:
    workflows = sorted(WORKFLOWS_DIR.glob("*.yml"))
    expected = {
        "_reusable-godot-game.yml",
        "ci-master.yml",
        "ci-platform.yml",
        "ci-road-rush.yml",
        "ci-aether-drift.yml",
        "ci-circuit-breaker.yml",
        "ci-orbital-foundry.yml",
        "ci-chrono.yml",
        "ci-tokenpilot.yml",
        "publish-standalone.yml",
        "release-apps.yml",
    }
    assert {w.name for w in workflows} == expected

    for wf_path in workflows:
        data = yaml.safe_load(wf_path.read_text(encoding="utf-8"))
        assert isinstance(data, dict)
        # Note: PyYAML parses unquoted 'on:' as boolean True
        triggers = data.get("on") if "on" in data else data.get(True)
        assert isinstance(triggers, dict), f"{wf_path.name} missing triggers"
        assert data.get("permissions") == {"contents": "read"}, f"{wf_path.name} must default contents: read"
        assert "concurrency" in data, f"{wf_path.name} missing concurrency block"
        assert isinstance(data.get("jobs"), dict) and data["jobs"], f"{wf_path.name} missing jobs"

    action_path = REPO_ROOT / ".github" / "actions" / "emit-artifact-metadata" / "action.yml"
    action_data = yaml.safe_load(action_path.read_text(encoding="utf-8"))
    assert action_data["runs"]["using"] == "composite"


def test_master_workflow_dispatch_inputs_and_app_workflows() -> None:
    master = yaml.safe_load((WORKFLOWS_DIR / "ci-master.yml").read_text(encoding="utf-8"))
    triggers = master.get("on") if "on" in master else master.get(True)
    dispatch_inputs = triggers["workflow_dispatch"]["inputs"]
    assert set(dispatch_inputs.keys()) == {"app", "platforms", "mode", "version", "validation"}
    assert dispatch_inputs["app"]["options"] == ["all", "road-rush", "chrono", "tokenpilot", "aether-drift", "circuit-breaker", "orbital-foundry"]

    for app in ("road-rush", "aether-drift", "circuit-breaker", "orbital-foundry", "chrono", "tokenpilot"):
        wf = yaml.safe_load((WORKFLOWS_DIR / f"ci-{app}.yml").read_text(encoding="utf-8"))
        wf_triggers = wf.get("on") if "on" in wf else wf.get(True)
        assert "workflow_call" in wf_triggers
        assert "workflow_dispatch" in wf_triggers

    rel = yaml.safe_load((WORKFLOWS_DIR / "release-apps.yml").read_text(encoding="utf-8"))
    assert rel["jobs"]["publish-release"]["permissions"] == {"contents": "write"}


def test_validator_detect_cli(capsys) -> None:
    validator = _load_validator()
    assert validator.main(["--detect", "apps/chrono/lib/main.dart"]) == 0
    out1 = json.loads(capsys.readouterr().out)
    assert out1 == {"affected": ["chrono"], "has_changes": True}

    assert validator.main(["--detect", "README.md"]) == 0
    out2 = json.loads(capsys.readouterr().out)
    assert out2 == {"affected": [], "has_changes": False}


def test_standalone_app_workflows_valid_yaml_and_self_contained() -> None:
    for app in ("road-rush", "aether-drift", "circuit-breaker", "orbital-foundry", "chrono", "tokenpilot"):
        wf_path = REPO_ROOT / "apps" / app / ".github" / "workflows" / "ci.yml"
        assert wf_path.is_file(), f"Missing standalone CI workflow: {wf_path}"
        raw = wf_path.read_text(encoding="utf-8")
        assert f"apps/{app}" not in raw, f"Standalone workflow {app} must not reference monorepo path"
        data = yaml.safe_load(raw)
        triggers = data.get("on") if "on" in data else data.get(True)
        assert isinstance(triggers, dict) and "push" in triggers and "workflow_dispatch" in triggers
        assert data.get("permissions") == {"contents": "read"}
        assert "concurrency" in data
        assert isinstance(data.get("jobs"), dict) and data["jobs"]
        assert "retention-days: 30" in raw, f"Standalone workflow {app} must retain artifacts for 30 days"
        assert "retention-days: 14" not in raw, f"Standalone workflow {app} still uses 14-day retention"
