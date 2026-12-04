"""Tests for appsuite-eng PreToolUse safety gate."""

from __future__ import annotations

import json
import subprocess
import sys
import unittest
from pathlib import Path

SCRIPT_PATH = Path(__file__).resolve().parent / "safety_gate.py"
sys.path.insert(0, str(SCRIPT_PATH.parent))

from safety_gate import evaluate_command  # noqa: E402


class SafetyGateTests(unittest.TestCase):
    def test_allows_safe_uv_and_git_commands(self) -> None:
        self.assertEqual(evaluate_command("uv run pytest")["decision"], "allow")
        self.assertEqual(evaluate_command("git status --short")["decision"], "allow")
        self.assertEqual(evaluate_command("rg -n foo docs/")["decision"], "allow")

    def test_defers_unlisted_commands_to_ask(self) -> None:
        self.assertEqual(evaluate_command("git commit -m test")["decision"], "ask")
        self.assertEqual(evaluate_command("uv pip list")["decision"], "ask")

    def test_blocks_global_pip_install(self) -> None:
        res = evaluate_command("pip install requests")
        self.assertEqual(res.get("decision"), "deny")

    def test_blocks_force_push_and_hard_reset(self) -> None:
        self.assertEqual(evaluate_command("git push --force origin main").get("decision"), "deny")
        self.assertEqual(evaluate_command("git reset --hard HEAD~1").get("decision"), "deny")

    def test_cli_stdin_stdout_contract(self) -> None:
        payload = json.dumps({
            "toolCall": {"name": "run_command", "args": {"CommandLine": "pip3 install foo"}}
        })
        proc = subprocess.run(
            ["uv", "run", "--no-project", str(SCRIPT_PATH)],
            input=payload,
            text=True,
            capture_output=True,
            check=True,
        )
        out = json.loads(proc.stdout)
        self.assertEqual(out["decision"], "deny")


if __name__ == "__main__":
    unittest.main(verbosity=2)
