"""PreToolUse safety gate for appsuite-eng Antigravity plugin."""

from __future__ import annotations

import json
import re
import sys

BLOCKED_PATTERNS: tuple[tuple[re.Pattern[str], str], ...] = (
    (
        re.compile(r"(?i)(?<![\w-])pip3?\s+install\b"),
        "Global pip install is forbidden; use `uv run` or uv-managed environments.",
    ),
    (
        re.compile(r"(?i)\bgit\s+push\b[^\r\n]*(--force|-f\b|--force-with-lease)"),
        "Force-pushing is blocked by repository safety policy.",
    ),
    (
        re.compile(r"(?i)\bgit\s+reset\s+--hard\b"),
        "Destructive `git reset --hard` is blocked without explicit recovery approval.",
    ),
)

SAFE_READONLY_OR_TEST_RE = re.compile(
    r"(?i)^\s*(?:"
    r"rg\b|git\s+(?:status|log|diff|show|branch|rev-parse|ls-files|subtree\s+split)\b|"
    r"uv\s+run\b|cargo\s+(?:test|check|clippy|fmt\s+--check)\b|"
    r"flutter\s+(?:test|analyze|doctor)\b|pnpm\s+(?:test|lint|check)\b|"
    r"Get-(?:Content|ChildItem|Location|Item)|Test-Path\b"
    r")"
)


def evaluate_command(command_line: str) -> dict[str, str]:
    """Return a valid PreToolUse decision dict ('allow', 'ask', or 'deny')."""
    for pattern, reason in BLOCKED_PATTERNS:
        if pattern.search(command_line):
            return {"decision": "deny", "reason": reason}
    if SAFE_READONLY_OR_TEST_RE.search(command_line):
        return {"decision": "allow", "reason": "Read-only or local verification command."}
    return {
        "decision": "ask",
        "reason": "Command is not on the read-only/test allowlist; deferring to user permission policy.",
    }


def main() -> int:
    raw = sys.stdin.read().strip()
    if not raw:
        print(json.dumps({"decision": "ask", "reason": "Empty hook payload."}))
        return 0
    payload = json.loads(raw)
    tool_call = payload.get("toolCall") or {}
    args = tool_call.get("args") or {}
    cmd = str(args.get("CommandLine") or "")
    print(json.dumps(evaluate_command(cmd)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
