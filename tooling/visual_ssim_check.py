"""Reusable SSIM visual regression checker for Godot golden PNG baselines."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from skimage.metrics import structural_similarity as ssim


def compare_directories(
    golden_dir: Path,
    current_dir: Path,
    threshold: float = 0.97,
    diff_dir: Path | None = None,
) -> dict[str, object]:
    if not golden_dir.is_dir():
        raise FileNotFoundError(f"Golden directory not found: {golden_dir}")
    if not current_dir.is_dir():
        raise FileNotFoundError(f"Current capture directory not found: {current_dir}")

    golden_files = sorted(golden_dir.glob("*.png"))
    if not golden_files:
        raise ValueError(f"No golden PNG files found in {golden_dir}")

    results: list[dict[str, object]] = []
    failed = 0

    for gpath in golden_files:
        cpath = current_dir / gpath.name
        if not cpath.is_file():
            failed += 1
            results.append({"name": gpath.name, "ok": False, "ssim": 0.0, "error": "missing_current"})
            continue

        g_img = np.asarray(Image.open(gpath).convert("RGB"))
        c_img = np.asarray(Image.open(cpath).convert("RGB"))
        if g_img.shape != c_img.shape:
            failed += 1
            results.append(
                {
                    "name": gpath.name,
                    "ok": False,
                    "ssim": 0.0,
                    "error": f"shape_mismatch:{g_img.shape}!={c_img.shape}",
                }
            )
            continue

        score, diff_map = ssim(g_img, c_img, channel_axis=2, full=True)
        passed = bool(score >= threshold)
        if not passed:
            failed += 1
            if diff_dir is not None:
                diff_dir.mkdir(parents=True, exist_ok=True)
                heat = np.clip((1.0 - diff_map) * 255.0, 0, 255).astype(np.uint8)
                side_by_side = np.concatenate([g_img, c_img, heat], axis=1)
                Image.fromarray(side_by_side).save(diff_dir / f"diff_{gpath.name}")

        results.append({"name": gpath.name, "ok": passed, "ssim": round(float(score), 6)})

    return {
        "ok": failed == 0,
        "threshold": threshold,
        "checked": len(results),
        "failed": failed,
        "results": results,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Evaluate SSIM between golden and current PNG captures.")
    parser.add_argument("--golden", type=Path, required=True)
    parser.add_argument("--current", type=Path, required=True)
    parser.add_argument("--threshold", type=float, default=0.97)
    parser.add_argument("--diff-dir", type=Path, default=None)
    args = parser.parse_args(argv)
    try:
        report = compare_directories(args.golden, args.current, args.threshold, args.diff_dir)
    except (FileNotFoundError, ValueError) as exc:
        print(json.dumps({"ok": False, "error": str(exc)}), file=sys.stderr)
        return 1
    print(json.dumps(report, indent=2))
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
