#!/usr/bin/env python3
"""Summarize regression logs, functional coverage, and Verilator code coverage."""

from __future__ import annotations

import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPORT = ROOT / "report"
LOGDIR = ROOT / "logs"


def parse_uvm(text: str) -> dict:
    def count(kind: str) -> int:
        matches = re.findall(rf"{kind}\s*:\s*(\d+)", text)
        return int(matches[-1]) if matches else 0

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
        if len(parts) == 2:
            try:
                data[parts[0]] = float(parts[1])
            except ValueError:
                continue
    return data


def merge_functional() -> dict:
    hits: dict[str, int] = {}
    case_avg = []
    for path in sorted(LOGDIR.glob("*.cov")):
        data = parse_coverage(path)
        if "func_avg" in data:
            case_avg.append(data["func_avg"])
        for line in path.read_text().splitlines():
            parts = line.split()
            if len(parts) == 3 and parts[0] == "bin":
                hits[parts[1]] = hits.get(parts[1], 0) | int(parts[2])
    merged = {}
    if hits:
        merged["func_merged"] = 100.0 * sum(hits.values()) / len(hits)
        merged["func_bins_hit"] = float(sum(hits.values()))
        merged["func_bins_total"] = float(len(hits))
    if case_avg:
        merged["func_case_avg"] = sum(case_avg) / len(case_avg)
    return merged


def rtl_line_coverage(info_path: Path) -> str:
    if not info_path.exists():
        return "rtl line coverage: no info file"
    files: dict[str, list[int]] = {}
    current = ""
    for line in info_path.read_text().splitlines():
        if line.startswith("SF:"):
            current = line[3:]
            files.setdefault(current, [0, 0])
        elif line.startswith("DA:") and current:
            _, count = line[3:].split(",")
            files[current][1] += 1
            if int(float(count)) > 0:
                files[current][0] += 1
    hit = tot = 0
    rows = []
    for name, (file_hit, file_tot) in sorted(files.items()):
        if not (name.startswith("rtl/") or "/rtl/" in name):
            continue
        pct = 100.0 * file_hit / file_tot if file_tot else 0.0
        rows.append(f"{pct:5.1f}%  {file_hit}/{file_tot}  {name}")
        hit += file_hit
        tot += file_tot
    total = f"rtl line: {100.0 * hit / tot:.1f}% ({hit}/{tot})" if tot else "rtl line: n/a"
    return "\n".join([total, *rows])


def code_coverage() -> str:
    dats = sorted(LOGDIR.glob("*.dat"))
    if not dats:
        return "code coverage: no coverage.dat"
    out = REPORT / "code_coverage.txt"
    cmd = ["verilator_coverage", "--annotate", str(REPORT / "annotate"), "-write-info", str(out)]
    cmd += [str(path) for path in dats]
    try:
        proc = subprocess.run(cmd, cwd=ROOT, text=True, capture_output=True)
        summary_proc = subprocess.run(
            ["verilator_coverage", "--report", "summary", *[str(path) for path in dats]],
            cwd=ROOT,
            text=True,
            capture_output=True,
        )
    except FileNotFoundError:
        return "code coverage: verilator_coverage not found"
    text = (proc.stdout + proc.stderr + "\n" + summary_proc.stdout + summary_proc.stderr).strip()
    (REPORT / "code_coverage_raw.txt").write_text(text + "\n")
    summary_lines = [
        line for line in (summary_proc.stdout + summary_proc.stderr).splitlines()
        if line.strip().startswith(("line", "toggle", "branch", "expr", "covergroup", "Coverage"))
    ]
    parts = summary_lines + ["", rtl_line_coverage(out)]
    return "\n".join(parts) if parts else "code coverage collected"


def main() -> None:
    REPORT.mkdir(exist_ok=True)
    regress_path = REPORT / "regress.json"
    results = json.loads(regress_path.read_text()) if regress_path.exists() else []
    cov = merge_functional() or parse_coverage(ROOT / "coverage.txt")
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
        lines.append("functional coverage (percent)")
        for key, value in cov.items():
            lines.append(f"- {key}: {value:.2f}")
        lines.append("")
    lines.append("## code coverage")
    lines.append("")
    lines.append("```")
    lines.append(code_coverage())
    lines.append("```")
    (REPORT / "summary.md").write_text("\n".join(lines) + "\n")
    print("\n".join(lines))


if __name__ == "__main__":
    main()
