#!/usr/bin/env python3
"""Run the chip-verify regression and collect logs."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOGDIR = ROOT / "logs"

CASES = [
    {"name": "gpio_smoke", "expect_fail": False},
    {"name": "gpio_illegal", "expect_fail": False},
    {"name": "gpio_irq", "expect_fail": False},
    {"name": "gpio_reset", "expect_fail": False},
    {"name": "timer_irq", "expect_fail": False},
    {"name": "timer_reset", "expect_fail": False},
    {"name": "uart_loopback", "expect_fail": False},
    {"name": "uart_irq", "expect_fail": False},
    {"name": "uart_reset", "expect_fail": False},
    {"name": "ddr_rw", "expect_fail": False},
    {"name": "ddr_bank", "expect_fail": False},
    {"name": "pcie_cfg", "expect_fail": False},
    {"name": "pcie_mem", "expect_fail": False},
    {"name": "pcie_illegal", "expect_fail": False},
    {"name": "soc_smoke", "expect_fail": False},
    {"name": "soc_illegal", "expect_fail": False},
    {"name": "soc_random", "expect_fail": False},
    {"name": "soc_irq", "expect_fail": False},
    {"name": "reset_values", "expect_fail": False},
    {"name": "soc_ddr", "expect_fail": False},
    {"name": "soc_pcie", "expect_fail": False},
    {"name": "gpio_bug", "bug": "BUG_GPIO_RDATA_SHIFT", "expect_fail": True},
    {"name": "timer_bug", "bug": "BUG_TIMER_MISS_IRQ", "expect_fail": True},
    {"name": "soc_illegal", "bug": "BUG_BRIDGE_NO_SLVERR", "expect_fail": True, "tag": "soc_bridge_bug"},
    {"name": "ddr_timing_bug", "bug": "BUG_DDR_TRCD", "expect_fail": True},
    {"name": "pcie_id_bug", "bug": "BUG_PCIE_BAD_ID", "expect_fail": True},
]


def saw_failure(text: str, returncode: int) -> bool:
    uvm_error = False
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("UVM_ERROR :") or stripped.startswith("UVM_FATAL :"):
            count = int(stripped.split(":")[-1].strip())
            if count:
                uvm_error = True
        if "issued before tRCD" in line or "issued before tRP" in line or "issued before tRAS" in line:
            return True
        if stripped.startswith("%Error") or "Assertion failed" in line:
            return True
    return returncode != 0 or uvm_error


def run_case(case: dict) -> dict:
    name = case["name"]
    bug = case.get("bug", "")
    tag = case.get("tag", name if not bug else f"{name}_{bug}")
    cmd = ["make", "sim", f"TEST={name}", "COV=1"]
    if bug:
        cmd.append(f"BUG={bug}")
    print("+", " ".join(cmd), flush=True)
    proc = subprocess.run(cmd, cwd=ROOT, text=True, capture_output=True)
    log_path = LOGDIR / f"{tag}.log"
    LOGDIR.mkdir(parents=True, exist_ok=True)
    text = proc.stdout + "\n" + proc.stderr
    log_path.write_text(text)
    cov_src = ROOT / "coverage.txt"
    if cov_src.exists():
        (LOGDIR / f"{tag}.cov").write_text(cov_src.read_text())
    failed = saw_failure(text, proc.returncode)
    expect_fail = bool(case.get("expect_fail"))
    passed = (not failed) if not expect_fail else failed
    return {
        "name": tag,
        "test": name,
        "bug": bug,
        "expect_fail": expect_fail,
        "returncode": proc.returncode,
        "failed": failed,
        "passed": passed,
        "log": str(log_path.relative_to(ROOT)),
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", help="run a single test name or tag")
    args = parser.parse_args()
    cases = CASES
    if args.only:
        cases = [c for c in CASES if c["name"] == args.only or c.get("tag") == args.only]
        if not cases:
            print(f"unknown case {args.only}", file=sys.stderr)
            return 2
    results = [run_case(c) for c in cases]
    out = ROOT / "report"
    out.mkdir(exist_ok=True)
    (out / "regress.json").write_text(json.dumps(results, indent=2) + "\n")
    failed = [r for r in results if not r["passed"]]
    for r in results:
        status = "PASS" if r["passed"] else "FAIL"
        print(f"{status} {r['name']}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
