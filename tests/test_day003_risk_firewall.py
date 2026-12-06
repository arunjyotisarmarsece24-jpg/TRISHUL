"""Automated verification tests for TRISHUL Day 003 Single-Cycle HFT Risk Firewall."""

from __future__ import annotations

import importlib.util
import shutil
import subprocess
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent
DAY3_DIR = REPO_ROOT / "day-by-day" / "day-003-hft-risk-firewall"


def _load_day3_module():
    spec = importlib.util.spec_from_file_location(
        "day3_risk_firewall_check", DAY3_DIR / "day3_risk_firewall_check.py"
    )
    mod = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(mod)
    return mod


def test_day003_hft_risk_firewall_rtl(tmp_path: Path) -> None:
    if shutil.which("iverilog") is None or shutil.which("vvp") is None:
        pytest.skip("iverilog / vvp not installed in PATH")

    vvp_path = tmp_path / "sim_day003.vvp"
    comp = subprocess.run(
        [
            "iverilog",
            "-g2012",
            "-Wall",
            "-o",
            str(vvp_path),
            str(DAY3_DIR / "hft_risk_firewall.sv"),
            str(DAY3_DIR / "tb_hft_risk_firewall.sv"),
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
    assert "PASS: tb_hft_risk_firewall all 1008 checks (8 directed + 1000 random) passed!" in sim.stdout


def test_day003_golden_and_gpu_batch_parity() -> None:
    mod = _load_day3_module()
    assert mod.risk_firewall_golden(True, False, True, 250, 10000, 1000) == (True, 0b0000, 1250)
    assert mod.risk_firewall_golden(True, True, True, 250, 10000, 1000) == (False, 0b0001, 1000)
    assert mod.risk_firewall_golden(True, False, True, 2500, 10000, 0) == (False, 0b0010, 0)
    assert mod.risk_firewall_golden(True, False, True, 500, 10000, 4700) == (False, 0b0100, 4700)
    assert mod.risk_firewall_golden(True, False, False, 200, 10500, -1000) == (False, 0b1000, -1000)
    assert mod.risk_firewall_golden(False, True, True, 5000, 9500, 4900) == (False, 0b1111, 4900)

    audit = mod.gpu_batch_risk_audit(n_orders=200_000)
    assert audit["orders"] == 200_000
    assert audit["parity_checked"] == 256
    assert 0.0 < audit["allow_pct"] < 100.0
