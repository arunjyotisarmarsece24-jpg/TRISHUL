"""
TRISHUL GPU Post-Quantum Cryptography (PQC) — Batched NTT Engine (q = 3329)
Bit-exact against `rtl/crypto/mod_arith.sv` & `rtl/crypto/ntt_butterfly.sv`.
Runs on NVIDIA CUDA (local RTX 4050 or Google Colab T4) with CPU fallback.
"""

from __future__ import annotations

import time
from typing import Dict, List, Tuple

import numpy as np
import torch

KYBER_Q = 3329
KYBER_N = 256
# Primitive 256th root of unity mod 3329: 17^128 ≡ -1 (mod 3329), 17^256 ≡ 1 (mod 3329)
KYBER_ZETA = 17


def get_device(prefer_cuda: bool = True) -> torch.device:
    if prefer_cuda and torch.cuda.is_available():
        return torch.device("cuda")
    return torch.device("cpu")


def bit_reverse(x: int, bits: int) -> int:
    res = 0
    for _ in range(bits):
        res = (res << 1) | (x & 1)
        x >>= 1
    return res


def kyber_barrett_mul_scalar(a: int, b: int) -> int:
    """Bit-exact software twin of `mod_arith.sv` Barrett modular multiplier."""
    prod = a * b
    q_hat = (prod * 5039) >> 24
    rem = prod - q_hat * KYBER_Q
    if rem >= KYBER_Q:
        rem -= KYBER_Q
    if rem >= KYBER_Q:
        rem -= KYBER_Q
    return rem


def ntt_butterfly_ct_scalar(a: int, b: int, omega: int) -> Tuple[int, int]:
    """Forward Cooley-Tukey butterfly matching `ntt_butterfly.sv` (inv=0)."""
    t = kyber_barrett_mul_scalar(b, omega)
    even = (a + t) % KYBER_Q
    odd = (a - t) % KYBER_Q
    return even, odd


def ntt_butterfly_gs_scalar(a: int, b: int, omega: int) -> Tuple[int, int]:
    """Inverse Gentleman-Sande butterfly matching `ntt_butterfly.sv` (inv=1)."""
    even = (a + b) % KYBER_Q
    diff = (a - b) % KYBER_Q
    odd = kyber_barrett_mul_scalar(diff, omega)
    return even, odd


def _build_ntt_tables(n: int = KYBER_N, q: int = KYBER_Q, root: int = KYBER_ZETA) -> Tuple[List[int], List[int], int]:
    """Build standard cyclic radix-2 DIT/DIF twiddle tables for size N=256 mod q=3329."""
    # Precompute powers of root
    fwd_twiddles: List[int] = []
    inv_twiddles: List[int] = []
    inv_root = pow(root, q - 2, q)

    m = 2
    while m <= n:
        w_m = pow(root, n // m, q)
        w = 1
        for _ in range(m // 2):
            fwd_twiddles.append(w)
            w = (w * w_m) % q
        m *= 2

    m = n
    while m >= 2:
        w_m = pow(inv_root, n // m, q)
        w = 1
        for _ in range(m // 2):
            inv_twiddles.append(w)
            w = (w * w_m) % q
        m //= 2

    n_inv = pow(n, q - 2, q)
    return fwd_twiddles, inv_twiddles, n_inv


def _bit_reverse_perm(n: int) -> np.ndarray:
    bits = n.bit_length() - 1
    return np.array([bit_reverse(i, bits) for i in range(n)], dtype=np.int64)


def ntt_forward_torch(polys: torch.Tensor) -> torch.Tensor:
    """
    Batched radix-2 Cooley-Tukey Forward NTT on GPU/CPU.
    Input: `polys` of shape (B, 256) with integer coefficients in [0, Q-1].
    """
    assert polys.ndim == 2 and polys.shape[1] == KYBER_N
    device = polys.device
    perm = torch.tensor(_bit_reverse_perm(KYBER_N), dtype=torch.long, device=device)
    x = polys[:, perm].to(torch.int64) % KYBER_Q

    half = 1
    m = 2
    while m <= KYBER_N:
        w_m = pow(KYBER_ZETA, KYBER_N // m, KYBER_Q)
        tw = torch.tensor([pow(w_m, j, KYBER_Q) for j in range(half)], dtype=torch.int64, device=device)
        x_view = x.view(polys.shape[0], KYBER_N // m, m)
        even = x_view[:, :, :half]
        odd = x_view[:, :, half:]
        t = (odd * tw.view(1, 1, half)) % KYBER_Q
        new_even = (even + t) % KYBER_Q
        new_odd = (even - t) % KYBER_Q
        x = torch.cat([new_even, new_odd], dim=-1).view(polys.shape[0], KYBER_N)
        half = m
        m *= 2
    return x


def ntt_inverse_torch(polys_ntt: torch.Tensor) -> torch.Tensor:
    """
    Batched radix-2 Gentleman-Sande Inverse NTT on GPU/CPU.
    Input: `polys_ntt` of shape (B, 256) in NTT domain.
    Returns original polynomials in [0, Q-1].
    """
    assert polys_ntt.ndim == 2 and polys_ntt.shape[1] == KYBER_N
    device = polys_ntt.device
    inv_root = pow(KYBER_ZETA, KYBER_Q - 2, KYBER_Q)
    n_inv = pow(KYBER_N, KYBER_Q - 2, KYBER_Q)

    x = polys_ntt.to(torch.int64) % KYBER_Q
    m = KYBER_N
    while m >= 2:
        half = m // 2
        w_m = pow(inv_root, KYBER_N // m, KYBER_Q)
        tw = torch.tensor([pow(w_m, j, KYBER_Q) for j in range(half)], dtype=torch.int64, device=device)
        x_view = x.view(polys_ntt.shape[0], KYBER_N // m, m)
        even = x_view[:, :, :half]
        odd = x_view[:, :, half:]
        new_even = (even + odd) % KYBER_Q
        diff = (even - odd) % KYBER_Q
        new_odd = (diff * tw.view(1, 1, half)) % KYBER_Q
        x = torch.cat([new_even, new_odd], dim=-1).view(polys_ntt.shape[0], KYBER_N)
        m //= 2

    perm = torch.tensor(_bit_reverse_perm(KYBER_N), dtype=torch.long, device=device)
    inv_perm = torch.argsort(perm)
    x = x[:, inv_perm]
    return (x * n_inv) % KYBER_Q


def poly_mul_ntt_torch(a: torch.Tensor, b: torch.Tensor) -> torch.Tensor:
    """Cyclic polynomial multiplication in Z_3329[X]/(X^256 - 1) via NTT."""
    a_ntt = ntt_forward_torch(a)
    b_ntt = ntt_forward_torch(b)
    c_ntt = (a_ntt * b_ntt) % KYBER_Q
    return ntt_inverse_torch(c_ntt)


def benchmark_pqc_ntt(batch_size: int = 8192, seed: int = 42) -> Dict[str, float | str | bool]:
    """Benchmark Batched PQC NTT on GPU (CUDA RTX/T4) vs CPU and verify round-trip."""
    rng = np.random.default_rng(seed)
    host_polys = rng.integers(0, KYBER_Q, size=(batch_size, KYBER_N), dtype=np.int64)

    cpu_t = torch.from_numpy(host_polys)
    t0 = time.perf_counter()
    cpu_ntt = ntt_forward_torch(cpu_t)
    cpu_rec = ntt_inverse_torch(cpu_ntt)
    cpu_ms = (time.perf_counter() - t0) * 1000.0
    cpu_ok = bool(torch.equal(cpu_t, cpu_rec))

    device = get_device(prefer_cuda=True)
    gpu_name = torch.cuda.get_device_name(0) if device.type == "cuda" else "CPU-only"
    gpu_t = cpu_t.to(device)

    # Warm-up
    _ = ntt_forward_torch(gpu_t[:64])
    if device.type == "cuda":
        torch.cuda.synchronize()

    t1 = time.perf_counter()
    gpu_ntt = ntt_forward_torch(gpu_t)
    gpu_rec = ntt_inverse_torch(gpu_ntt)
    if device.type == "cuda":
        torch.cuda.synchronize()
    gpu_ms = (time.perf_counter() - t1) * 1000.0
    gpu_ok = bool(torch.equal(gpu_t, gpu_rec))

    # 8 stages * 128 butterflies per poly, forward + inverse = 2 * 1024 butterflies/poly
    total_butterflies = batch_size * 2048
    throughput_mbf_s = (total_butterflies / (gpu_ms / 1000.0)) / 1e6

    return {
        "device": gpu_name,
        "batch_size": batch_size,
        "cpu_ms": round(cpu_ms, 3),
        "gpu_ms": round(gpu_ms, 3),
        "speedup_x": round(cpu_ms / max(gpu_ms, 1e-6), 2),
        "throughput_m_butterflies_per_sec": round(throughput_mbf_s, 2),
        "cpu_exact_match": cpu_ok,
        "gpu_exact_match": gpu_ok,
    }


if __name__ == "__main__":
    print(benchmark_pqc_ntt())
