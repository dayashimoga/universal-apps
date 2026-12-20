"""Unit tests for read-only append-only token ledger deduplication audit."""

from __future__ import annotations

import importlib.util
import json
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]


def _load_ledger_audit():
    if "ledger_audit" in sys.modules:
        return sys.modules["ledger_audit"]
    mod_path = REPO_ROOT / "platform" / "app-registry" / "ledger_audit.py"
    spec = importlib.util.spec_from_file_location("ledger_audit", mod_path)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    sys.modules["ledger_audit"] = mod
    spec.loader.exec_module(mod)
    return mod


def test_audit_ledger_deduplicates_keeping_latest_timestamp(tmp_path: Path) -> None:
    ledger_audit = _load_ledger_audit()
    ledger = tmp_path / "token_ledger.jsonl"
    rows = [
        {
            "subphase_id": "S13-P13.1-SP13.1.1",
            "timestamp_utc": "2026-12-05T04:55:00Z",
            "estimated_tokens": 13400,
        },
        {
            "subphase_id": "S13-P13.1-SP13.1.1",
            "timestamp_utc": "2026-12-05T04:56:00Z",
            "estimated_tokens": 13000,
        },
        {
            "subphase_id": "SP16.1.1",
            "timestamp_utc": "2026-12-20T05:50:00Z",
            "budget_tokens": 8000,
            "actual_tokens": 5200,
        },
    ]
    ledger.write_text("\n".join(json.dumps(r) for r in rows) + "\n", encoding="utf-8")

    summary = ledger_audit.audit_ledger(ledger)
    assert summary["total_rows"] == 3
    assert summary["unique_subphases"] == 2
    assert summary["duplicate_count"] == 1
    assert summary["duplicate_subphases"] == ["S13-P13.1-SP13.1.1"]
    assert summary["total_estimated_tokens"] == 18200


def test_audit_ledger_cli_on_repo_ledger_and_errors(tmp_path: Path, capsys) -> None:
    ledger_audit = _load_ledger_audit()
    rc = ledger_audit.main(["--ledger", str(REPO_ROOT / "tooling" / "token_ledger.jsonl")])
    assert rc == 0
    out = json.loads(capsys.readouterr().out)
    assert out["duplicate_count"] >= 2
    assert out["unique_subphases"] == out["total_rows"] - out["duplicate_count"]
    assert out["total_estimated_tokens"] > 0

    missing = tmp_path / "missing.jsonl"
    assert ledger_audit.main(["--ledger", str(missing)]) == 1
    err_json = json.loads(capsys.readouterr().err)
    assert err_json["ok"] is False

    bad = tmp_path / "bad.jsonl"
    bad.write_text("{not-json}\n", encoding="utf-8")
    assert ledger_audit.main(["--ledger", str(bad)]) == 1
