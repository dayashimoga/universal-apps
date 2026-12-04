"""Lightweight secret and forbidden credential-file scanner."""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

FORBIDDEN_FILENAMES = frozenset({".env", ".env.local", ".env.production", "id_rsa", "id_ed25519"})
FORBIDDEN_SUFFIXES = frozenset({".pem", ".key", ".p12", ".jks", ".keystore", ".mobileprovision"})
SKIP_DIRS = frozenset({".git", ".venv", "node_modules", "target", "build", ".dart_tool", "__pycache__"})

SECRET_PATTERNS: tuple[tuple[str, re.Pattern[str]], ...] = (
    ("github_token", re.compile(r"\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9_]{20,}\b")),
    ("github_pat", re.compile(r"\bgithub_pat_[A-Za-z0-9_]{20,}\b")),
    ("aws_access_key", re.compile(r"\bAKIA[0-9A-Z]{16}\b")),
    ("private_key_header", re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH |PGP )?PRIVATE KEY-----")),
)


def scan_directory(target: Path) -> list[dict[str, str | int]]:
    """Return list of secret findings under target directory."""
    findings: list[dict[str, str | int]] = []
    if not target.exists():
        return findings

    for path in target.rglob("*"):
        if any(part in SKIP_DIRS for part in path.parts):
            continue
        if not path.is_file():
            continue
        rel = path.relative_to(target).as_posix()
        if path.name in FORBIDDEN_FILENAMES or path.suffix.lower() in FORBIDDEN_SUFFIXES:
            findings.append({"file": rel, "line": 0, "rule": "forbidden_credential_file"})
            continue
        try:
            text = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        for lineno, line in enumerate(text.splitlines(), start=1):
            for rule_name, pattern in SECRET_PATTERNS:
                if pattern.search(line):
                    findings.append({"file": rel, "line": lineno, "rule": rule_name})
    return findings


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Scan directory for exposed secrets or credential files.")
    parser.add_argument("--path", default=".")
    args = parser.parse_args(argv)
    findings = scan_directory(Path(args.path).resolve())
    print(json.dumps({"ok": len(findings) == 0, "findings": findings}, indent=2))
    return 0 if not findings else 1


if __name__ == "__main__":
    raise SystemExit(main())
