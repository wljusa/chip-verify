#!/usr/bin/env python3
"""Summarize regression logs and coverage dumps."""

from __future__ import annotations

import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPORT = ROOT / "report"


def parse_uvm(text: str) -> dict:
    def count(kind: str) -> int:
        m = re.search(rf"{kind}\s*:\s*(\d+)", text)
        return int(m.group(1)) if m else 0

    return {
        "uvm_error": count("UVM_ERROR"),
        "uvm_fatal": count("UVM_FATAL"),
        "uvm_warning": count("UVM_WARNING"),
    }


def parse_coverage(path: Path) -> dict:
    data = {}
    if not path.exists():
        return data
    for line in path.read_text().splitlines():
        parts = line.split()
        if len(parts) == 2 and parts[1].isdigit():
            data[parts[0]] = int(parts[1])
    return data


def merge_coverage() -> dict:
    merged = {}
    for path in sorted((ROOT / "logs").glob("*.cov")):
        for key, value in parse_coverage(path).items():
            if key in ("bins_hit", "bins_total"):
                continue
            merged[key] = merged.get(key, 0) + value
    bins = ["write", "read", "error", "wait", "gpio", "timer", "uart"]
    merged["bins_hit"] = sum(1 for key in bins if merged.get(key, 0) > 0)
    merged["bins_total"] = len(bins)
    return merged


def main() -> None:
    REPORT.mkdir(exist_ok=True)
    regress_path = REPORT / "regress.json"
    results = json.loads(regress_path.read_text()) if regress_path.exists() else []
    cov = merge_coverage() or parse_coverage(ROOT / "coverage.txt")
    lines = ["# chip-verify regression report", ""]
    passed = 0
    for item in results:
        log = ROOT / item["log"]
        stats = parse_uvm(log.read_text() if log.exists() else "")
        status = "PASS" if item["passed"] else "FAIL"
        if item["passed"]:
            passed += 1
        lines.append(
            f"- {status} `{item['name']}` errors={stats['uvm_error']} fatals={stats['uvm_fatal']}"
        )
    lines += ["", f"passed {passed}/{len(results)}", ""]
    if cov:
        hit = cov.get("bins_hit", 0)
        total = cov.get("bins_total", 0)
        lines.append(f"coverage bins {hit}/{total}")
        for key, value in cov.items():
            lines.append(f"- {key}: {value}")
    (REPORT / "summary.md").write_text("\n".join(lines) + "\n")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
