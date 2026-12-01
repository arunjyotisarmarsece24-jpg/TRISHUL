"""Verification tests for Fixed-Point HFT Risk Reference & GPU Quant Backtester/VaR."""

import torch

from gpu.hft_quant_gpu import (
    FixedPointHftReference,
    RiskLimits,
    generate_synthetic_lob_ticks,
    gpu_hft_strategy_sweep,
    gpu_monte_carlo_var,
)


def test_fixed_point_hft_reference_matches_rtl_rules() -> None:
    ref = FixedPointHftReference(RiskLimits())
    d1 = ref.step(100 << 16, 10, 0, auth_ok=True, reset_ema=True)
    assert d1["trade_signal"] == 0 and d1["order_approved"] is False

    d2 = ref.step(108 << 16, 10, 0, auth_ok=True)
    assert d2["trade_signal"] == 1 and d2["order_approved"] is True and d2["reject_reason"] == 0

    d3 = ref.step(200 << 16, 10, 0, auth_ok=True)
    assert d3["order_approved"] is False and (d3["reject_reason"] & 0b1000) == 0b1000

    d4 = ref.step(110 << 16, 10, 0, auth_ok=False)
    assert d4["order_approved"] is False and (d4["reject_reason"] & 0b0001) == 0b0001


def test_gpu_hft_sweep_and_var_parity() -> None:
    prices_np, imb_np = generate_synthetic_lob_ticks(n_assets=16, n_ticks=256, seed=99)
    cpu_res = gpu_hft_strategy_sweep(torch.from_numpy(prices_np), torch.from_numpy(imb_np))

    if torch.cuda.is_available():
        gpu_res = gpu_hft_strategy_sweep(
            torch.from_numpy(prices_np).cuda(),
            torch.from_numpy(imb_np).cuda(),
        )
        assert abs(cpu_res["mean_total_return_pct"] - gpu_res["mean_total_return_pct"]) < 1e-3
        assert abs(cpu_res["best_asset_sharpe"] - gpu_res["best_asset_sharpe"]) < 1e-2

    var_res = gpu_monte_carlo_var(n_paths=10_000, horizon_steps=32)
    assert var_res["var_99_usd"] > 0
    assert var_res["cvar_99_usd"] >= var_res["var_99_usd"]
