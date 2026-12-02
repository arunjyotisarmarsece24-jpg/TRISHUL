"""
TRISHUL Interactive Verification & Waveform Dashboard Server (Flask).
Lets you inspect Day-by-Day RTL truth tables, VCD waveforms, pytest suite
results, and RTX / Colab T4 GPU CUDA benchmarks in a local web UI.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Dict, List

import torch
from flask import Flask, jsonify, render_template

from dashboard.vcd_parser import parse_vcd
from gpu.hft_quant_gpu import benchmark_hft_gpu
from gpu.pqc_ntt_gpu import benchmark_pqc_ntt

REPO_ROOT = Path(__file__).resolve().parent.parent
DAY1_DIR = REPO_ROOT / "day-by-day" / "day-001-counter"
DAY2_DIR = REPO_ROOT / "day-by-day" / "day-002-q16-fixed-point"

# Import Day 1 & Day 2 helpers dynamically because folder names use hyphens
import importlib.util

_day1_spec = importlib.util.spec_from_file_location(
    "day1_golden_and_gpu_check",
    DAY1_DIR / "day1_golden_and_gpu_check.py",
)
_day1_mod = importlib.util.module_from_spec(_day1_spec)  # type: ignore[arg-type]
assert _day1_spec is not None and _day1_spec.loader is not None
_day1_spec.loader.exec_module(_day1_mod)

_day2_spec = importlib.util.spec_from_file_location(
    "day2_golden_and_gpu_check",
    DAY2_DIR / "day2_golden_and_gpu_check.py",
)
_day2_mod = importlib.util.module_from_spec(_day2_spec)  # type: ignore[arg-type]
assert _day2_spec is not None and _day2_spec.loader is not None
_day2_spec.loader.exec_module(_day2_mod)


def create_app() -> Flask:
    app = Flask(
        __name__,
        template_folder=str(Path(__file__).resolve().parent / "templates"),
    )

    @app.get("/")
    def index():
        return render_template("index.html")

    @app.get("/api/overview")
    def overview():
        day_folders: List[Dict[str, object]] = []
        day_root = REPO_ROOT / "day-by-day"
        if day_root.exists():
            for p in sorted(day_root.iterdir()):
                if p.is_dir() and re.match(r"day-\d{3}-", p.name):
                    files = sorted(f.name for f in p.iterdir() if f.is_file())
                    day_folders.append({"name": p.name, "files": files})

        return jsonify(
            {
                "repo_root": str(REPO_ROOT),
                "iverilog_available": shutil.which("iverilog") is not None,
                "gtkwave_available": shutil.which("gtkwave") is not None,
                "cuda_available": torch.cuda.is_available(),
                "gpu_name": torch.cuda.get_device_name(0) if torch.cuda.is_available() else "CPU-only",
                "day_folders": day_folders,
            }
        )

    @app.post("/api/run/day1")
    def run_day1():
        if shutil.which("iverilog") is None or shutil.which("vvp") is None:
            return jsonify({"ok": False, "error": "iverilog/vvp not found in PATH"}), 500

        with tempfile.TemporaryDirectory() as tmp:
            vvp_file = Path(tmp) / "sim_day1.vvp"
            comp = subprocess.run(
                [
                    "iverilog",
                    "-g2012",
                    "-Wall",
                    "-o",
                    str(vvp_file),
                    "param_counter.sv",
                    "tb_param_counter.sv",
                ],
                cwd=str(DAY1_DIR),
                capture_output=True,
                text=True,
                check=False,
            )
            if comp.returncode != 0:
                return jsonify({"ok": False, "error": comp.stderr or comp.stdout}), 500

            sim = subprocess.run(
                ["vvp", str(vvp_file)],
                cwd=str(DAY1_DIR),
                capture_output=True,
                text=True,
                check=False,
            )

        vcd_path = DAY1_DIR / "tb_param_counter.vcd"
        vcd_data = parse_vcd(vcd_path) if vcd_path.exists() else {"signals": [], "end_time": 0, "timescale": "1ps"}
        golden = _day1_mod.simulate_counter_golden(width=8, cycles=260)
        gpu_latency = _day1_mod.analyze_hft_and_pqc_timing_on_device()

        # Parse table rows from testbench output
        rows = []
        for line in sim.stdout.splitlines():
            if "|" in line and "ns" in line and "Time" not in line:
                parts = [p.strip() for p in line.split("|")]
                if len(parts) == 8:
                    rows.append(
                        {
                            "time": parts[0],
                            "rst_n": parts[1],
                            "en": parts[2],
                            "load": parts[3],
                            "clear": parts[4],
                            "count": parts[5],
                            "overflow": parts[6],
                            "event": parts[7],
                        }
                    )

        passed = (sim.returncode == 0) and ("PASS:" in sim.stdout) and ("FAIL:" not in sim.stdout)
        return jsonify(
            {
                "ok": passed,
                "stdout": sim.stdout,
                "rows": rows,
                "vcd": vcd_data,
                "golden": golden,
                "gpu_latency": gpu_latency,
            }
        )

    @app.post("/api/run/day2")
    def run_day2():
        if shutil.which("iverilog") is None or shutil.which("vvp") is None:
            return jsonify({"ok": False, "error": "iverilog/vvp not found in PATH"}), 500

        with tempfile.TemporaryDirectory() as tmp:
            vvp_file = Path(tmp) / "sim_day2.vvp"
            comp = subprocess.run(
                [
                    "iverilog",
                    "-g2012",
                    "-Wall",
                    "-o",
                    str(vvp_file),
                    "q16_16_alu.sv",
                    "tb_q16_16_alu.sv",
                ],
                cwd=str(DAY2_DIR),
                capture_output=True,
                text=True,
                check=False,
            )
            if comp.returncode != 0:
                return jsonify({"ok": False, "error": comp.stderr or comp.stdout}), 500

            sim = subprocess.run(
                ["vvp", str(vvp_file)],
                cwd=str(DAY2_DIR),
                capture_output=True,
                text=True,
                check=False,
            )

        vcd_path = DAY2_DIR / "tb_q16_16_alu.vcd"
        vcd_data = parse_vcd(vcd_path) if vcd_path.exists() else {"signals": [], "end_time": 0, "timescale": "1ps"}
        gpu_quant = _day2_mod.analyze_q16_snr_on_device(n_samples=250_000)

        rows = []
        for line in sim.stdout.splitlines():
            if "|" in line and "ns" in line and "Time" not in line:
                parts = [p.strip() for p in line.split("|")]
                if len(parts) >= 5:
                    rows.append(
                        {
                            "time": parts[0],
                            "op": parts[1],
                            "inputs": parts[2],
                            "outputs": parts[3],
                            "event": parts[4],
                        }
                    )

        passed = (sim.returncode == 0) and ("PASS:" in sim.stdout) and ("FAIL:" not in sim.stdout)
        return jsonify(
            {
                "ok": passed,
                "stdout": sim.stdout,
                "rows": rows,
                "vcd": vcd_data,
                "gpu_quantization": gpu_quant,
            }
        )

    @app.post("/api/run/pytest")
    def run_pytest():
        proc = subprocess.run(
            [sys.executable, "-m", "pytest", "-v"],
            cwd=str(REPO_ROOT),
            capture_output=True,
            text=True,
            check=False,
        )
        tests = []
        for line in proc.stdout.splitlines():
            m = re.match(r"^(tests/\S+)\s+(PASSED|FAILED|SKIPPED)\s+\[", line.strip())
            if m:
                tests.append({"name": m.group(1), "status": m.group(2)})
        return jsonify(
            {
                "ok": proc.returncode == 0,
                "returncode": proc.returncode,
                "tests": tests,
                "stdout": proc.stdout,
                "stderr": proc.stderr,
            }
        )

    @app.post("/api/run/gpu")
    def run_gpu():
        pqc = benchmark_pqc_ntt(batch_size=8192)
        hft = benchmark_hft_gpu()
        return jsonify({"ok": True, "pqc_ntt_gpu": pqc, "hft_quant_gpu": hft})

    @app.post("/api/run/soc")
    def run_soc():
        if shutil.which("iverilog") is None or shutil.which("vvp") is None:
            return jsonify({"ok": False, "error": "iverilog/vvp not found in PATH"}), 500

        sims = [
            (
                "PQC NTT & BIST",
                ["rtl/crypto/mod_arith.sv", "rtl/crypto/ntt_butterfly.sv", "rtl/crypto/lfsr_trng_bist.sv", "rtl/tb/tb_mod_ntt.sv"],
            ),
            (
                "HFT Risk Engine",
                ["rtl/hft/hft_order_risk_engine.sv", "rtl/tb/tb_hft_engine.sv"],
            ),
            (
                "RISC-V SoC End-to-End",
                [
                    "rtl/common/param_counter.sv",
                    "rtl/crypto/mod_arith.sv",
                    "rtl/crypto/ntt_butterfly.sv",
                    "rtl/crypto/lfsr_trng_bist.sv",
                    "rtl/hft/hft_order_risk_engine.sv",
                    "rtl/riscv/trishul_rv32i_core.sv",
                    "rtl/riscv/trishul_soc_top.sv",
                    "rtl/tb/tb_trishul_soc.sv",
                ],
            ),
        ]

        results = []
        all_ok = True
        with tempfile.TemporaryDirectory() as tmp:
            for idx, (label, srcs) in enumerate(sims):
                vvp_file = Path(tmp) / f"sim_{idx}.vvp"
                comp = subprocess.run(
                    ["iverilog", "-g2012", "-Wall", "-o", str(vvp_file)] + srcs,
                    cwd=str(REPO_ROOT),
                    capture_output=True,
                    text=True,
                    check=False,
                )
                if comp.returncode != 0:
                    all_ok = False
                    results.append({"name": label, "ok": False, "output": comp.stderr or comp.stdout})
                    continue
                sim = subprocess.run(
                    ["vvp", str(vvp_file)],
                    cwd=str(REPO_ROOT),
                    capture_output=True,
                    text=True,
                    check=False,
                )
                ok = (sim.returncode == 0) and ("PASS:" in sim.stdout) and ("FAIL:" not in sim.stdout)
                if not ok:
                    all_ok = False
                results.append({"name": label, "ok": ok, "output": sim.stdout.strip()})

        return jsonify({"ok": all_ok, "simulations": results})

    return app
