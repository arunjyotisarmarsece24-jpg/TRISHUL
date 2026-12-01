"""Unified GPU benchmark runner for TRISHUL (Cybersecurity PQC NTT + HFT Quant)."""

import json
from gpu.pqc_ntt_gpu import benchmark_pqc_ntt
from gpu.hft_quant_gpu import benchmark_hft_gpu


def main() -> None:
    results = {
        "pqc_ntt_gpu": benchmark_pqc_ntt(batch_size=8192),
        "hft_quant_gpu": benchmark_hft_gpu(),
    }
    print(json.dumps(results, indent=2))


if __name__ == "__main__":
    main()
