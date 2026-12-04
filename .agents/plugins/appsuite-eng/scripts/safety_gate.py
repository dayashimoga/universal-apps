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


def evaluate_command(command_line: str) -> dict[str, str]:
    """Return a PreToolUse hook decision dict for a proposed shell command."""
    for pattern, reason in BLOCKED_PATTERNS:
        if pattern.search(command_line):
            return {"decision": "deny", "reason": reason}
    return {}


def main() -> int:
    raw = sys.stdin.read().strip()
    if not raw:
        print("{}")
        return 0
    payload = json.loads(raw)
    tool_call = payload.get("toolCall") or {}
    args = tool_call.get("args") or {}
    cmd = str(args.get("CommandLine") or "")
    print(json.dumps(evaluate_command(cmd)))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
