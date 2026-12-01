"""
TRISHUL GPU HFT Quantitative Finance & Pre-Trade Risk Engine
1. Bit-exact Q16.16 fixed-point software model matching `rtl/hft/hft_order_risk_engine.sv`
2. Vectorized PyTorch CUDA (RTX 4050 / Google Colab T4) multi-strategy alpha sweep
3. GPU Monte Carlo Value-at-Risk (VaR 99% & Expected Shortfall CVaR) engine
"""

from __future__ import annotations

import time
from dataclasses import dataclass
from typing import Dict, List, Tuple

import numpy as np
import torch


def _arith_rshift(x: int, shift: int) -> int:
    """Signed 32-bit arithmetic right shift matching Verilog `>>>`."""
    x32 = ((x + (1 << 31)) & 0xFFFFFFFF) - (1 << 31)
    return x32 >> shift


@dataclass
class RiskLimits:
    max_order_qty: int = 50
    max_position: int = 100
    min_price_q16: int = 90 << 16
    max_price_q16: int = 150 << 16
    spread_thresh_q16: int = 1 << 15  # 0.5


class FixedPointHftReference:
    """Cycle-by-cycle bit-exact reference for `hft_order_risk_engine.sv`."""

    def __init__(self, limits: RiskLimits) -> None:
        self.limits = limits
        self.ema_initialized = False
        self.fast_ema = 0
        self.slow_ema = 0

    def step(
        self,
        price_q16: int,
        order_qty: int,
        current_pos: int,
        auth_ok: bool = True,
        kill_switch: bool = False,
        reset_ema: bool = False,
    ) -> Dict[str, int | bool]:
        if (not self.ema_initialized) or reset_ema:
            next_fast = price_q16
            next_slow = price_q16
        else:
            next_fast = self.fast_ema + _arith_rshift(price_q16 - self.fast_ema, 2)
            next_slow = self.slow_ema + _arith_rshift(price_q16 - self.slow_ema, 4)

        if next_fast > next_slow + self.limits.spread_thresh_q16:
            sig = 1
        elif next_fast + self.limits.spread_thresh_q16 < next_slow:
            sig = -1
        else:
            sig = 0

        fail_auth = (not auth_ok) or kill_switch
        fail_qty = (order_qty == 0) or (order_qty > self.limits.max_order_qty)
        fail_collar = (price_q16 < self.limits.min_price_q16) or (price_q16 > self.limits.max_price_q16)
        proposed_pos = current_pos + (order_qty if sig == 1 else (-order_qty if sig == -1 else 0))
        fail_pos = abs(proposed_pos) > self.limits.max_position

        reason_mask = (int(fail_collar) << 3) | (int(fail_pos) << 2) | (int(fail_qty) << 1) | int(fail_auth)
        approved = (sig != 0) and (reason_mask == 0)

        self.ema_initialized = True
        self.fast_ema = next_fast
        self.slow_ema = next_slow

        return {
            "trade_signal": sig,
            "order_approved": approved,
            "reject_reason": reason_mask,
            "fast_ema_q16": next_fast,
            "slow_ema_q16": next_slow,
        }


def generate_synthetic_lob_ticks(
    n_assets: int = 64,
    n_ticks: int = 8192,
    seed: int = 7,
) -> Tuple[np.ndarray, np.ndarray]:
    """Generate realistic tick prices & order-book imbalance features for GPU backtesting."""
    rng = np.random.default_rng(seed)
    # Mean-reverting + momentum jump micro-returns
    shocks = rng.normal(0.0, 0.0008, size=(n_assets, n_ticks))
    imbalance = np.tanh(rng.normal(0.0, 1.0, size=(n_assets, n_ticks)))
    returns = shocks + 0.00025 * np.roll(imbalance, 1, axis=1)
    returns[:, 0] = 0.0
    prices = 100.0 * np.exp(np.cumsum(returns, axis=1))
    return prices.astype(np.float32), imbalance.astype(np.float32)


def gpu_hft_strategy_sweep(
    prices: torch.Tensor,
    imbalance: torch.Tensor,
    alpha_fast: float = 0.25,
    alpha_slow: float = 0.0625,
    imbalance_thresh: float = 0.25,
    tx_cost_bps: float = 0.5,
) -> Dict[str, float]:
    """
    Vectorized dual-EMA + order-book imbalance alpha backtest on GPU/CPU.
    `prices` and `imbalance`: shape (N_assets, T_ticks)
    """
    n_assets, n_ticks = prices.shape
    device = prices.device

    fast = prices[:, 0].clone()
    slow = prices[:, 0].clone()
    pos = torch.zeros(n_assets, dtype=torch.float32, device=device)
    pnl_steps = torch.zeros((n_assets, n_ticks - 1), dtype=torch.float32, device=device)

    one_minus_fast = 1.0 - alpha_fast
    one_minus_slow = 1.0 - alpha_slow
    cost_frac = tx_cost_bps * 1e-4

    for t in range(1, n_ticks):
        px_prev = prices[:, t - 1]
        px_curr = prices[:, t]
        fast = alpha_fast * px_curr + one_minus_fast * fast
        slow = alpha_slow * px_curr + one_minus_slow * slow

        bull = (fast > slow) & (imbalance[:, t] > imbalance_thresh)
        bear = (fast < slow) & (imbalance[:, t] < -imbalance_thresh)
        target_pos = torch.where(bull, 1.0, torch.where(bear, -1.0, 0.0))

        turnover = torch.abs(target_pos - pos)
        ret = (px_curr - px_prev) / px_prev
        pnl_steps[:, t - 1] = target_pos * ret - turnover * cost_frac
        pos = target_pos

    mean_step = pnl_steps.mean(dim=1)
    std_step = pnl_steps.std(dim=1).clamp_min(1e-8)
    # Annualized Sharpe assuming ~252 * 23400 ticks/year scale proxy
    sharpe = (mean_step / std_step) * float(np.sqrt(n_ticks))
    total_pnl = pnl_steps.sum(dim=1)

    return {
        "mean_total_return_pct": round(float(total_pnl.mean().item() * 100.0), 4),
        "best_asset_sharpe": round(float(sharpe.max().item()), 3),
        "mean_asset_sharpe": round(float(sharpe.mean().item()), 3),
    }


def gpu_monte_carlo_var(
    n_paths: int = 100_000,
    horizon_steps: int = 64,
    portfolio_value: float = 1_000_000.0,
    sigma_step: float = 0.002,
    device: torch.device | None = None,
    seed: int = 123,
) -> Dict[str, float | str]:
    """Compute 99% VaR and Expected Shortfall (CVaR) on GPU (RTX / Colab T4)."""
    if device is None:
        device = torch.device("cuda" if torch.cuda.is_available() else "cpu")

    gen = torch.Generator(device=device)
    gen.manual_seed(seed)

    if device.type == "cuda":
        torch.cuda.synchronize()
    t0 = time.perf_counter()

    z = torch.randn((n_paths, horizon_steps), generator=gen, device=device, dtype=torch.float32)
    log_ret = (-0.5 * sigma_step * sigma_step) + sigma_step * z
    terminal_ret = torch.exp(log_ret.sum(dim=1)) - 1.0
    pnl = portfolio_value * terminal_ret

    losses = -pnl
    var_99 = torch.quantile(losses, 0.99).item()
    cvar_99 = losses[losses >= var_99].mean().item()

    if device.type == "cuda":
        torch.cuda.synchronize()
    elapsed_ms = (time.perf_counter() - t0) * 1000.0

    return {
        "device": torch.cuda.get_device_name(0) if device.type == "cuda" else "CPU-only",
        "n_paths": n_paths,
        "var_99_usd": round(float(var_99), 2),
        "cvar_99_usd": round(float(cvar_99), 2),
        "elapsed_ms": round(elapsed_ms, 3),
    }


def benchmark_hft_gpu() -> Dict[str, object]:
    """Run CPU vs GPU HFT strategy sweep and Monte Carlo VaR benchmark."""
    prices_np, imb_np = generate_synthetic_lob_ticks(n_assets=4096, n_ticks=512)
    prices_cpu = torch.from_numpy(prices_np)
    imb_cpu = torch.from_numpy(imb_np)

    t0 = time.perf_counter()
    cpu_metrics = gpu_hft_strategy_sweep(prices_cpu, imb_cpu)
    cpu_ms = (time.perf_counter() - t0) * 1000.0

    device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
    prices_dev = prices_cpu.to(device)
    imb_dev = imb_cpu.to(device)

    if device.type == "cuda":
        _ = gpu_hft_strategy_sweep(prices_dev[:16, :64], imb_dev[:16, :64])
        torch.cuda.synchronize()

    t1 = time.perf_counter()
    gpu_metrics = gpu_hft_strategy_sweep(prices_dev, imb_dev)
    if device.type == "cuda":
        torch.cuda.synchronize()
    gpu_ms = (time.perf_counter() - t1) * 1000.0

    var_cpu = gpu_monte_carlo_var(n_paths=500_000, device=torch.device("cpu"))
    if device.type == "cuda":
        _ = gpu_monte_carlo_var(n_paths=4096, device=device)
    var_gpu = gpu_monte_carlo_var(n_paths=500_000, device=device)

    return {
        "device": torch.cuda.get_device_name(0) if device.type == "cuda" else "CPU-only",
        "assets_x_ticks": "4096x512",
        "backtest_cpu_ms": round(cpu_ms, 3),
        "backtest_gpu_ms": round(gpu_ms, 3),
        "backtest_speedup_x": round(cpu_ms / max(gpu_ms, 1e-6), 2),
        "backtest_metrics": gpu_metrics,
        "cpu_metrics": cpu_metrics,
        "monte_carlo_var_cpu_ms": var_cpu["elapsed_ms"],
        "monte_carlo_var_gpu": var_gpu,
        "monte_carlo_speedup_x": round(float(var_cpu["elapsed_ms"]) / max(float(var_gpu["elapsed_ms"]), 1e-6), 2),
    }


if __name__ == "__main__":
    print(benchmark_hft_gpu())
