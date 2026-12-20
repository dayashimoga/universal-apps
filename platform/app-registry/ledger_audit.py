"""Read-only audit and deduplication view over append-only tooling/token_ledger.jsonl."""

from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

DEFAULT_LEDGER = Path(__file__).resolve().parents[2] / "tooling" / "token_ledger.jsonl"


def _parse_timestamp(raw: Any) -> datetime:
    if not isinstance(raw, str) or not raw.strip():
        return datetime.min.replace(tzinfo=timezone.utc)
    text = raw.strip()
    if text.endswith("Z"):
        text = text[:-1] + "+00:00"
    dt = datetime.fromisoformat(text)
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc)


def _extract_tokens(row: dict[str, Any]) -> int:
    for key in ("estimated_tokens", "actual_tokens", "measured_tokens"):
        val = row.get(key)
        if isinstance(val, (int, float)) and not isinstance(val, bool):
            return int(val)
    return 0


def audit_ledger(ledger_path: Path) -> dict[str, Any]:
    """Parse `ledger_path` read-only, deduplicate by subphase_id keeping latest timestamp."""
    if not ledger_path.is_file():
        raise FileNotFoundError(f"Token ledger not found: {ledger_path}")

    total_rows = 0
    latest_by_id: dict[str, tuple[datetime, int, dict[str, Any]]] = {}
    duplicate_ids: list[str] = []

    for line_no, raw_line in enumerate(
        ledger_path.read_text(encoding="utf-8").splitlines(), start=1
    ):
        line = raw_line.strip()
        if not line:
            continue
        try:
            row = json.loads(line)
        except json.JSONDecodeError as exc:
            raise ValueError(f"Invalid JSON at {ledger_path}:{line_no}: {exc}") from exc
        if not isinstance(row, dict):
            raise ValueError(f"Expected JSON object at {ledger_path}:{line_no}")
        subphase_id = row.get("subphase_id")
        if not isinstance(subphase_id, str) or not subphase_id.strip():
            raise ValueError(f"Missing subphase_id at {ledger_path}:{line_no}")

        total_rows += 1
        ts = _parse_timestamp(row.get("timestamp_utc"))
        existing = latest_by_id.get(subphase_id)
        if existing is None:
            latest_by_id[subphase_id] = (ts, line_no, row)
        else:
            duplicate_ids.append(subphase_id)
            prev_ts, prev_line, _ = existing
            if (ts, line_no) >= (prev_ts, prev_line):
                latest_by_id[subphase_id] = (ts, line_no, row)

    total_estimated_tokens = sum(_extract_tokens(entry[2]) for entry in latest_by_id.values())
    return {
        "ledger_path": str(ledger_path),
        "total_rows": total_rows,
        "unique_subphases": len(latest_by_id),
        "duplicate_count": len(duplicate_ids),
        "duplicate_subphases": sorted(set(duplicate_ids)),
        "total_estimated_tokens": total_estimated_tokens,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Read-only deduplicating audit for token_ledger.jsonl")
    parser.add_argument("--ledger", type=Path, default=DEFAULT_LEDGER, help="Path to token_ledger.jsonl")
    args = parser.parse_args(argv)
    try:
        summary = audit_ledger(args.ledger)
    except (FileNotFoundError, ValueError) as exc:
        print(json.dumps({"ok": False, "error": str(exc)}), file=sys.stderr)
        return 1
    print(json.dumps(summary, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
