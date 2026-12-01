"""Pytest wrapper that compiles and runs every TRISHUL SystemVerilog testbench via iverilog/vvp."""

from __future__ import annotations

import shutil
import subprocess
from pathlib import Path
from typing import List

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent


def _run_iverilog(sources: List[str], out_name: str, tmp_path: Path) -> str:
    if shutil.which("iverilog") is None or shutil.which("vvp") is None:
        pytest.skip("iverilog / vvp not installed in PATH")

    vvp_path = tmp_path / f"{out_name}.vvp"
    cmd_compile = ["iverilog", "-g2012", "-Wall", "-o", str(vvp_path)] + sources
    comp = subprocess.run(
        cmd_compile,
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        check=False,
    )
    assert comp.returncode == 0, f"iverilog failed:\n{comp.stderr}\n{comp.stdout}"
    assert comp.stderr.strip() == "", f"iverilog emitted warnings/errors:\n{comp.stderr}"

    sim = subprocess.run(
        ["vvp", str(vvp_path)],
        cwd=str(REPO_ROOT),
        capture_output=True,
        text=True,
        check=False,
    )
    assert sim.returncode == 0, f"vvp failed:\n{sim.stdout}\n{sim.stderr}"
    assert "PASS:" in sim.stdout, f"Expected PASS in simulation output:\n{sim.stdout}"
    assert "FAIL:" not in sim.stdout, f"Unexpected FAIL in simulation output:\n{sim.stdout}"
    return sim.stdout


def test_day001_param_counter_rtl(tmp_path: Path) -> None:
    out = _run_iverilog(
        [
            "day-by-day/day-001-counter/param_counter.sv",
            "day-by-day/day-001-counter/tb_param_counter.sv",
        ],
        "sim_day001",
        tmp_path,
    )
    # Clean up VCD generated in repo root by tb_param_counter
    vcd = REPO_ROOT / "tb_param_counter.vcd"
    if vcd.exists():
        vcd.unlink()
    assert "PASS: tb_param_counter" in out


def test_pqc_mod_ntt_bist_rtl(tmp_path: Path) -> None:
    out = _run_iverilog(
        [
            "rtl/crypto/mod_arith.sv",
            "rtl/crypto/ntt_butterfly.sv",
            "rtl/crypto/lfsr_trng_bist.sv",
            "rtl/tb/tb_mod_ntt.sv",
        ],
        "sim_mod_ntt",
        tmp_path,
    )
    assert "PASS: tb_mod_ntt" in out


def test_hft_order_risk_engine_rtl(tmp_path: Path) -> None:
    out = _run_iverilog(
        [
            "rtl/hft/hft_order_risk_engine.sv",
            "rtl/tb/tb_hft_engine.sv",
        ],
        "sim_hft",
        tmp_path,
    )
    assert "PASS: tb_hft_engine" in out


def test_riscv_soc_end_to_end_rtl(tmp_path: Path) -> None:
    out = _run_iverilog(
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
        "sim_soc",
        tmp_path,
    )
    assert "PASS: tb_trishul_soc" in out
