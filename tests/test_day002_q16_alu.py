"""Automated verification tests for TRISHUL Day 002 Q16.16 Fixed-Point Saturation ALU."""

from __future__ import annotations

import importlib.util
import shutil
import subprocess
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent
DAY2_DIR = REPO_ROOT / "day-by-day" / "day-002-q16-fixed-point"


def _load_day2_module():
    spec = importlib.util.spec_from_file_location(
        "day2_golden_and_gpu_check", DAY2_DIR / "day2_golden_and_gpu_check.py"
    )
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(mod)
    return mod


def test_day002_q16_16_alu_rtl(tmp_path: Path) -> None:
    if shutil.which("iverilog") is None or shutil.which("vvp") is None:
        pytest.skip("iverilog / vvp not installed in PATH")

    vvp_path = tmp_path / "sim_day002.vvp"
    comp = subprocess.run(
        [
            "iverilog",
            "-g2012",
            "-Wall",
            "-o",
            str(vvp_path),
            str(DAY2_DIR / "q16_16_alu.sv"),
            str(DAY2_DIR / "tb_q16_16_alu.sv"),
        ],
        cwd=str(tmp_path),
        capture_output=True,
        text=True,
        check=False,
    )
    assert comp.returncode == 0, f"iverilog failed:\n{comp.stderr}\n{comp.stdout}"
    assert comp.stderr.strip() == "", f"iverilog warnings:\n{comp.stderr}"

    sim = subprocess.run(
        ["vvp", str(vvp_path)],
        cwd=str(tmp_path),
        capture_output=True,
        text=True,
        check=False,
    )
    assert sim.returncode == 0, f"vvp failed:\n{sim.stdout}\n{sim.stderr}"
    assert "PASS: tb_q16_16_alu all 1011 checks (11 directed + 1000 random) passed!" in sim.stdout


def test_day002_golden_and_gpu_quantization() -> None:
    mod = _load_day2_module()
    # Edge cases: ABS(INT32_MIN), RNE tie-to-even, positive/negative saturation
    assert mod.q16_alu_golden(4, mod.Q_MIN, 0) == (mod.Q_MAX, True, False, False)
    assert mod.q16_alu_golden(2, 1, 0x8000) == (0, False, False, True)
    assert mod.q16_alu_golden(2, 3, 0x8000) == (2, False, False, False)
    assert mod.q16_alu_golden(0, mod.Q_MAX, 0x10000) == (mod.Q_MAX, True, False, False)
    assert mod.q16_alu_golden(1, mod.Q_MIN, 0x10000) == (mod.Q_MIN, False, True, False)

    metrics = mod.analyze_q16_snr_on_device(n_samples=200_000)
    assert abs(metrics["rne_bias_lsb"]) < abs(metrics["trunc_bias_lsb"])
    assert metrics["sqnr_rne_db"] > 80.0
