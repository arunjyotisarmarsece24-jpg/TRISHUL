"""
TRISHUL Day 003 — Single-Cycle HFT Pre-Trade Risk Firewall Verification
========================================================================
1. Python golden reference model for the 4-gate pre-trade risk firewall.
2. Icarus Verilog SystemVerilog cosimulation (8 directed + 1,000 random orders).
3. PyTorch CUDA (RTX 4050, with CPU fallback) 1,000,000-order batch risk-gate
   throughput & bit-exact parity audit against the Python/RTL golden model.
"""

from __future__ import annotations

import shutil
import subprocess
import tempfile
import time
from pathlib import Path
from typing import Dict, Tuple

import torch

DAY3_DIR = Path(__file__).resolve().parent


def risk_firewall_golden(
    auth_ok: bool,
    kill_switch: bool,
    is_buy: bool,
    order_qty: int,
    order_price: int,
    cur_pos: int,
    max_order_qty: int = 1000,
    max_abs_pos: int = 5000,
    collar_low: int = 9900,
    collar_high: int = 10100,
) -> Tuple[bool, int, int]:
    """Exact bit-true model matching hft_risk_firewall.sv."""
    next_pos = cur_pos + order_qty if is_buy else cur_pos - order_qty
    mask = 0
    if (not auth_ok) or kill_switch:
        mask |= 0b0001
    if order_qty == 0 or order_qty > max_order_qty:
        mask |= 0b0010
    if max_abs_pos < 0 or next_pos > max_abs_pos or next_pos < -max_abs_pos:
        mask |= 0b0100
    if order_price < collar_low or order_price > collar_high:
        mask |= 0b1000
    allow = mask == 0
    proj_pos = next_pos if allow else cur_pos
    return allow, mask, proj_pos


def run_rtl_cosim() -> bool:
    """Compile and run hft_risk_firewall.sv with Icarus Verilog."""
    if shutil.which("iverilog") is None or shutil.which("vvp") is None:
        return False
    with tempfile.TemporaryDirectory() as tmp:
        tmp_path = Path(tmp)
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
        if comp.returncode != 0 or comp.stderr.strip() != "":
            raise RuntimeError(f"iverilog failed:\n{comp.stderr}\n{comp.stdout}")
        sim = subprocess.run(
            ["vvp", str(vvp_path)],
            cwd=str(tmp_path),
            capture_output=True,
            text=True,
            check=False,
        )
        if sim.returncode != 0:
            raise RuntimeError(f"vvp failed:\n{sim.stdout}\n{sim.stderr}")
        for line in sim.stdout.splitlines():
            if line.startswith("AUDIT") or line.startswith("PASS:"):
                print(line)
        return "PASS: tb_hft_risk_firewall all 1008 checks" in sim.stdout


def gpu_batch_risk_audit(n_orders: int = 1_000_000) -> Dict[str, float | int | str]:
    """Benchmark 1M pre-trade risk gate evaluations on RTX 4050 CUDA (or CPU)."""
    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    gen = torch.Generator(device="cpu").manual_seed(2026)

    auth_ok = torch.rand(n_orders, generator=gen) > 0.02
    kill_switch = torch.rand(n_orders, generator=gen) < 0.01
    is_buy = torch.rand(n_orders, generator=gen) > 0.5
    order_qty = torch.randint(0, 1200, (n_orders,), generator=gen, dtype=torch.int64)
    order_price = torch.randint(9850, 10150, (n_orders,), generator=gen, dtype=torch.int64)
    cur_pos = torch.randint(-4800, 4801, (n_orders,), generator=gen, dtype=torch.int64)

    auth_d = auth_ok.to(device)
    kill_d = kill_switch.to(device)
    buy_d = is_buy.to(device)
    qty_d = order_qty.to(device)
    px_d = order_price.to(device)
    pos_d = cur_pos.to(device)

    if device.type == "cuda":
        torch.cuda.synchronize()
    t0 = time.perf_counter()

    next_pos = torch.where(buy_d, pos_d + qty_d, pos_d - qty_d)
    g0 = (~auth_d) | kill_d
    g1 = (qty_d == 0) | (qty_d > 1000)
    g2 = (next_pos > 5000) | (next_pos < -5000)
    g3 = (px_d < 9900) | (px_d > 10100)
    mask = g0.to(torch.int32) | (g1.to(torch.int32) << 1) | (g2.to(torch.int32) << 2) | (g3.to(torch.int32) << 3)
    allow = mask == 0

    if device.type == "cuda":
        torch.cuda.synchronize()
    elapsed_ms = (time.perf_counter() - t0) * 1000.0

    # Cross-check first 256 samples bit-for-bit against scalar golden model
    mask_cpu = mask[:256].cpu().tolist()
    allow_cpu = allow[:256].cpu().tolist()
    for i in range(256):
        g_allow, g_mask, _ = risk_firewall_golden(
            bool(auth_ok[i].item()),
            bool(kill_switch[i].item()),
            bool(is_buy[i].item()),
            int(order_qty[i].item()),
            int(order_price[i].item()),
            int(cur_pos[i].item()),
        )
        assert allow_cpu[i] == g_allow and mask_cpu[i] == g_mask

    allow_rate = 100.0 * float(allow.float().mean().item())
    dev_name = torch.cuda.get_device_name(0) if device.type == "cuda" else "cpu"
    return {
        "device": dev_name,
        "orders": n_orders,
        "elapsed_ms": round(elapsed_ms, 3),
        "allow_pct": round(allow_rate, 2),
        "parity_checked": 256,
    }


def main() -> None:
    rtl_ok = run_rtl_cosim()
    print(f"Day 003 RTL Cosim: {rtl_ok}")
    audit = gpu_batch_risk_audit()
    print(f"Day 003 GPU Batch Risk Audit: {audit}")
    if not rtl_ok:
        raise SystemExit("RTL cosimulation failed or iverilog missing")
    print("PASS: Day 003 Single-Cycle HFT Pre-Trade Risk Firewall verified!")


if __name__ == "__main__":
    main()
