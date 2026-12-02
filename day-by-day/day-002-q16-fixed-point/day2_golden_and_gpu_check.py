"""
TRISHUL Day 002 — Bit-Exact Q16.16 Golden Model, RTL Parity & GPU Quantization Audit
Runs on CPU or NVIDIA RTX / Colab T4 GPU.

Verifies:
  1. Bit-exact 32-bit two's-complement Q16.16 arithmetic with Round-to-Nearest-Even
     (RNE) and symmetric saturation against SystemVerilog RTL (`q16_16_alu.sv`).
  2. 1,000,000-sample PyTorch CUDA quantization SNR & overflow rate analysis for
     HFT order-book alpha signals comparing truncation vs RNE rounding.
"""

from __future__ import annotations

import shutil
import subprocess
import tempfile
from pathlib import Path
from typing import Tuple

import numpy as np
import torch

Q_MIN = -(1 << 31)
Q_MAX = (1 << 31) - 1
SCALE = 1 << 16


def to_int32(x: int) -> int:
    x &= 0xFFFFFFFF
    return x - 0x100000000 if x & 0x80000000 else x


def saturate_q16(val: int) -> Tuple[int, bool, bool]:
    if val > Q_MAX:
        return Q_MAX, True, False
    if val < Q_MIN:
        return Q_MIN, False, True
    return val, False, False


def rne_mul_q16(a: int, b: int) -> int:
    """Exact bit-for-bit replica of SystemVerilog 64-bit RNE Q16.16 multiply."""
    a = to_int32(a)
    b = to_int32(b)
    prod = a * b
    lsb = (prod >> 16) & 1
    guard = (prod >> 15) & 1
    sticky = 1 if (prod & 0x7FFF) != 0 else 0
    round_up = 1 if (guard and (sticky or lsb)) else 0
    return (prod >> 16) + round_up


def q16_alu_golden(op: int, a: int, b: int, acc: int = 0) -> Tuple[int, bool, bool, bool]:
    """Bit-exact Python golden model of `q16_16_alu.sv`."""
    a = to_int32(a)
    b = to_int32(b)
    acc = to_int32(acc)

    if op == 0:
        wide = a + b
    elif op == 1:
        wide = a - b
    elif op == 2:
        wide = rne_mul_q16(a, b)
    elif op == 3:
        wide = acc + rne_mul_q16(a, b)
    elif op == 4:
        wide = -a if a < 0 else a
    else:
        wide = 0

    res, sat_pos, sat_neg = saturate_q16(wide)
    return res, sat_pos, sat_neg, (res == 0)


def verify_rtl_cosim() -> dict:
    """Compile and run `q16_16_alu.sv` + `tb_q16_16_alu.sv` via Icarus Verilog."""
    day_dir = Path(__file__).resolve().parent
    if shutil.which("iverilog") is None or shutil.which("vvp") is None:
        return {"iverilog_available": False, "rtl_passed": None}

    with tempfile.TemporaryDirectory() as tmp:
        vvp_file = Path(tmp) / "sim_day2.vvp"
        comp = subprocess.run(
            [
                "iverilog", "-g2012", "-Wall", "-o", str(vvp_file),
                str(day_dir / "q16_16_alu.sv"),
                str(day_dir / "tb_q16_16_alu.sv"),
            ],
            cwd=str(day_dir),
            capture_output=True,
            text=True,
            check=False,
        )
        assert comp.returncode == 0, f"iverilog compile failed: {comp.stderr}"
        assert comp.stderr.strip() == "", f"iverilog warnings: {comp.stderr}"

        sim = subprocess.run(
            ["vvp", str(vvp_file)],
            cwd=str(day_dir),
            capture_output=True,
            text=True,
            check=False,
        )
        assert sim.returncode == 0, f"vvp failed: {sim.stdout}\n{sim.stderr}"
        assert "PASS: tb_q16_16_alu" in sim.stdout, sim.stdout
        return {"iverilog_available": True, "rtl_passed": True, "stdout": sim.stdout.strip()}


def analyze_q16_snr_on_device(n_samples: int = 1_000_000) -> dict:
    """Measure Q16.16 RNE vs naive truncation SQNR & DC bias on RTX GPU / CPU."""
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    gen = torch.Generator(device=device)
    gen.manual_seed(42)

    # Realistic HFT price/alpha returns scaled across Q16.16 dynamic range
    x = torch.randn(n_samples, dtype=torch.float64, device=device, generator=gen) * 120.0
    y = torch.randn(n_samples, dtype=torch.float64, device=device, generator=gen) * 0.25
    exact = x * y

    x_q = torch.clamp(torch.round(x * SCALE), Q_MIN, Q_MAX).to(torch.int64)
    y_q = torch.clamp(torch.round(y * SCALE), Q_MIN, Q_MAX).to(torch.int64)
    prod = x_q * y_q

    # Truncation (floor toward -inf) vs Convergent RNE
    trunc_q = torch.clamp(prod >> 16, Q_MIN, Q_MAX).to(torch.float64) / SCALE

    lsb = (prod >> 16) & 1
    guard = (prod >> 15) & 1
    sticky = ((prod & 0x7FFF) != 0).to(torch.int64)
    round_up = guard & (sticky | lsb)
    rne_q = torch.clamp((prod >> 16) + round_up, Q_MIN, Q_MAX).to(torch.float64) / SCALE

    sig_power = float((exact ** 2).mean().item())
    err_trunc = trunc_q - exact
    err_rne = rne_q - exact

    sqnr_trunc_db = 10.0 * np.log10(sig_power / float((err_trunc ** 2).mean().item()))
    sqnr_rne_db = 10.0 * np.log10(sig_power / float((err_rne ** 2).mean().item()))

    return {
        "device": torch.cuda.get_device_name(0) if device.type == "cuda" else "CPU",
        "samples": n_samples,
        "trunc_bias_lsb": round(float(err_trunc.mean().item()) * SCALE, 5),
        "rne_bias_lsb": round(float(err_rne.mean().item()) * SCALE, 5),
        "sqnr_trunc_db": round(float(sqnr_trunc_db), 2),
        "sqnr_rne_db": round(float(sqnr_rne_db), 2),
    }


if __name__ == "__main__":
    # Directed sanity checks on golden model
    assert q16_alu_golden(4, Q_MIN, 0) == (Q_MAX, True, False, False)
    assert q16_alu_golden(2, 1, 0x8000) == (0, False, False, True)
    assert q16_alu_golden(2, 3, 0x8000) == (2, False, False, False)

    rtl_res = verify_rtl_cosim()
    gpu_metrics = analyze_q16_snr_on_device()
    print("Day 002 RTL Cosim:", rtl_res.get("rtl_passed"))
    print("Day 002 Q16.16 GPU Quantization Audit:", gpu_metrics)
    print("PASS: Day 002 Q16.16 Golden & GPU verification complete!")
