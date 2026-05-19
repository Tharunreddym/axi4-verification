#!/usr/bin/env python3
"""
AXI4 UVM Regression Runner

Runs the AXI4 UVM testbench on VCS, Questa, or Xcelium and writes a JSON
summary generated from real simulator logs. This script does not create or
estimate coverage numbers manually; coverage is only reported when the
simulator log contains a coverage summary.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RTL_DIR = PROJECT_ROOT / "rtl"
TB_DIR = PROJECT_ROOT / "tb"
ASSERT_DIR = PROJECT_ROOT / "assertions"
REPORT_DIR = PROJECT_ROOT / "reports"

TESTS = [
    "base_test",
    "burst_write_test",
    "burst_read_test",
    "random_stress_test",
]

SRC_FILES = [
    str(TB_DIR / "interfaces" / "axi4_if.sv"),
    str(RTL_DIR / "axi4_slave_ctrl.sv"),
    str(ASSERT_DIR / "axi4_assertions.sv"),
    str(TB_DIR / "uvm" / "axi4_pkg.sv"),
    str(TB_DIR / "tests" / "base_test.sv"),
    str(TB_DIR / "tests" / "burst_write_test.sv"),
    str(TB_DIR / "tests" / "burst_read_test.sv"),
    str(TB_DIR / "tests" / "random_stress_test.sv"),
    str(TB_DIR / "top" / "axi4_tb_top.sv"),
]


def get_compile_cmd(sim: str, work_dir: Path) -> list[str]:
    incdir = str(TB_DIR / "uvm")

    if sim == "vcs":
        return [
            "vcs", "-sverilog", "-ntb_opts", "uvm-1.2",
            "-timescale=1ns/1ps",
            f"+incdir+{incdir}",
            "-cm", "line+cond+fsm+tgl+branch+assert",
            "-debug_access+all",
            "-o", str(work_dir / "simv"),
        ] + SRC_FILES

    if sim == "questa":
        return [
            "vlog", "-sv",
            "-timescale", "1ns/1ps",
            "-work", str(work_dir / "work"),
            f"+incdir+{incdir}",
            "-L", "uvm",
        ] + SRC_FILES

    if sim == "xcelium":
        return [
            "xrun", "-sv", "-uvm",
            "-timescale", "1ns/1ps",
            "-incdir", incdir,
            "-coverage", "all",
            "-compile",
            "-xmlibdirpath", str(work_dir),
        ] + SRC_FILES

    raise ValueError(f"Unsupported simulator: {sim}")


def get_sim_cmd(sim: str, test_name: str, seed: int, work_dir: Path) -> list[str]:
    log_path = work_dir / "logs" / f"{test_name}_seed{seed}_{sim}.log"

    if sim == "vcs":
        return [
            str(work_dir / "simv"),
            f"+UVM_TESTNAME={test_name}",
            f"+ntb_random_seed={seed}",
            "-cm", "line+cond+fsm+tgl+branch+assert",
            "-cm_dir", str(work_dir / "coverage" / test_name),
            "-l", str(log_path),
        ]

    if sim == "questa":
        return [
            "vsim", "-c",
            "-coverage",
            "-sv_seed", str(seed),
            "-voptargs=+acc=npr",
            f"+UVM_TESTNAME={test_name}",
            "-l", str(log_path),
            "-work", str(work_dir / "work"),
            "-do", "run -all; coverage report -cvg -details; coverage report -assert -details; quit -f",
            "axi4_tb_top",
        ]

    if sim == "xcelium":
        return [
            "xrun", "-R",
            f"+UVM_TESTNAME={test_name}",
            "-svseed", str(seed),
            "-coverage", "all",
            "-xmlibdirpath", str(work_dir),
            "-l", str(log_path),
        ]

    raise ValueError(f"Unsupported simulator: {sim}")


def run_cmd(cmd: list[str], desc: str) -> tuple[int, str, float]:
    print(f"\n{'=' * 72}")
    print(f"  {desc}")
    print(f"  CMD: {' '.join(cmd)}")
    print(f"{'=' * 72}")

    start = time.time()
    result = subprocess.run(cmd, capture_output=True, text=True)
    elapsed = time.time() - start
    combined_output = "\n".join(x for x in [result.stdout, result.stderr] if x)

    status = "PASS" if result.returncode == 0 else "FAIL"
    print(f"  [{status}] {elapsed:.1f}s")
    if result.returncode != 0 and combined_output:
        print(combined_output[-2000:])

    return result.returncode, combined_output, elapsed


def parse_uvm_counts(text: str) -> dict[str, int]:
    counts = {"UVM_INFO": 0, "UVM_WARNING": 0, "UVM_ERROR": 0, "UVM_FATAL": 0}
    for sev in counts:
        matches = re.findall(rf"\b{sev}\s*:\s*(\d+)", text)
        if matches:
            counts[sev] = int(matches[-1])
    return counts


def parse_coverage_summary(text: str) -> tuple[list[dict[str, float]], dict[str, float]]:
    patterns = {
        "Write covergroup": r"Write\s+CG\s*:\s*([0-9]+(?:\.[0-9]+)?)%",
        "Read covergroup": r"Read\s+CG\s*:\s*([0-9]+(?:\.[0-9]+)?)%",
        "Strobe covergroup": r"Strobe\s+CG\s*:\s*([0-9]+(?:\.[0-9]+)?)%",
    }
    coverage = []
    summary = {}
    for name, pattern in patterns.items():
        match = re.search(pattern, text, flags=re.IGNORECASE)
        if match:
            pct = float(match.group(1))
            coverage.append({"name": name, "pct": pct})
            key = name.lower().replace(" ", "_")
            summary[key] = pct

    if coverage:
        summary["total"] = round(sum(item["pct"] for item in coverage) / len(coverage), 1)
    return coverage, summary


def read_log_or_output(work_dir: Path, test_name: str, seed: int, sim: str, cmd_output: str) -> tuple[str, Path]:
    log_path = work_dir / "logs" / f"{test_name}_seed{seed}_{sim}.log"
    if log_path.exists():
        return log_path.read_text(errors="replace"), log_path
    return cmd_output, log_path


def main() -> int:
    parser = argparse.ArgumentParser(description="AXI4 UVM regression runner")
    parser.add_argument("--sim", choices=["vcs", "questa", "xcelium"], default="vcs")
    parser.add_argument("--tests", nargs="*", default=None)
    parser.add_argument("--seed", default="1", help="Integer seed, or 'random'")
    parser.add_argument("--work-dir", default=None)
    args = parser.parse_args()

    tests = args.tests if args.tests else TESTS
    seed = int(time.time()) if args.seed == "random" else int(args.seed)
    work_dir = Path(args.work_dir) if args.work_dir else PROJECT_ROOT / "work"

    (work_dir / "logs").mkdir(parents=True, exist_ok=True)
    (work_dir / "coverage").mkdir(parents=True, exist_ok=True)
    REPORT_DIR.mkdir(parents=True, exist_ok=True)

    if args.sim == "questa":
        questa_lib = work_dir / "work"
        if not questa_lib.exists():
            rc, _, _ = run_cmd(["vlib", str(questa_lib)], "CREATING QUESTA WORK LIBRARY")
            if rc != 0:
                print("\n*** Could not create Questa work library. Is Questa/ModelSim installed? ***")
                return 1

    rc, compile_output, compile_time = run_cmd(get_compile_cmd(args.sim, work_dir), "COMPILING")
    if rc != 0:
        print("\n*** COMPILATION FAILED — no regression results were generated. ***")
        return 1

    results: dict[str, dict] = {}
    merged_coverage: list[dict[str, float]] = []
    coverage_summary: dict[str, float] = {}

    for test in tests:
        rc, sim_output, elapsed = run_cmd(get_sim_cmd(args.sim, test, seed, work_dir), f"SIMULATING {test}")
        log_text, log_path = read_log_or_output(work_dir, test, seed, args.sim, sim_output)
        counts = parse_uvm_counts(log_text)
        cov, cov_summary = parse_coverage_summary(log_text)
        if cov:
            merged_coverage = cov
            coverage_summary = cov_summary

        passed = rc == 0 and counts["UVM_ERROR"] == 0 and counts["UVM_FATAL"] == 0
        results[test] = {
            "status": "PASS" if passed else "FAIL",
            "seed": seed,
            "returncode": rc,
            "uvm_errors": counts["UVM_ERROR"],
            "uvm_fatals": counts["UVM_FATAL"],
            "duration_s": round(elapsed, 2),
            "log": str(log_path.relative_to(PROJECT_ROOT)) if log_path.exists() else None,
        }

    total = len(results)
    passed = sum(1 for item in results.values() if item["status"] == "PASS")
    all_passed = passed == total

    print(f"\n{'=' * 72}")
    print(f"  REGRESSION SUMMARY — {datetime.now().isoformat(timespec='seconds')}")
    print(f"  Simulator : {args.sim}")
    print(f"  Seed      : {seed}")
    print(f"  Passed    : {passed}/{total}")
    print(f"{'=' * 72}")
    for name, info in results.items():
        mark = "✓" if info["status"] == "PASS" else "✗"
        print(f"  [{mark}] {name:25s} {info['status']}")

    report = {
        "data_source": "simulator",
        "timestamp": datetime.now().isoformat(timespec="seconds"),
        "simulator": args.sim,
        "seed": seed,
        "compile_returncode": rc,
        "compile_time_s": round(compile_time, 2),
        "results": results,
    }
    if merged_coverage:
        report["coverage"] = merged_coverage
        report["coverage_summary"] = coverage_summary
    else:
        report["coverage"] = None
        report["coverage_summary"] = None
        report["coverage_notes"] = "No coverage summary was parsed from the simulator log. Do not claim coverage percentages from this run."

    report_path = REPORT_DIR / "regression_results.json"
    report_path.write_text(json.dumps(report, indent=2))
    print(f"\n  JSON report: {report_path.relative_to(PROJECT_ROOT)}")

    return 0 if all_passed else 1


if __name__ == "__main__":
    sys.exit(main())
