"""Verification tests for PQC Modular Arithmetic & GPU/CPU Batched NTT."""

import numpy as np
import torch

from gpu.pqc_ntt_gpu import (
    KYBER_N,
    KYBER_Q,
    kyber_barrett_mul_scalar,
    ntt_butterfly_ct_scalar,
    ntt_butterfly_gs_scalar,
    ntt_forward_torch,
    ntt_inverse_torch,
    poly_mul_ntt_torch,
)


def test_barrett_matches_exact_modulo() -> None:
    rng = np.random.default_rng(101)
    pairs = [(0, 0), (1, 3328), (3328, 3328), (1234, 2345), (500, 1729)]
    pairs.extend(zip(rng.integers(0, KYBER_Q, 500).tolist(), rng.integers(0, KYBER_Q, 500).tolist()))
    for a, b in pairs:
        assert kyber_barrett_mul_scalar(int(a), int(b)) == (int(a) * int(b)) % KYBER_Q


def test_butterfly_matches_rtl_firmware_vectors() -> None:
    assert ntt_butterfly_ct_scalar(1234, 2345, 17) == (1151, 1317)
    assert ntt_butterfly_gs_scalar(1000, 500, 1729) == (1500, 2289)


def test_ntt_roundtrip_and_poly_mul_cpu_and_cuda() -> None:
    rng = np.random.default_rng(2026)
    a_np = rng.integers(0, KYBER_Q, size=(16, KYBER_N), dtype=np.int64)
    b_np = rng.integers(0, KYBER_Q, size=(16, KYBER_N), dtype=np.int64)

    devices = [torch.device("cpu")]
    if torch.cuda.is_available():
        devices.append(torch.device("cuda"))

    for dev in devices:
        a_t = torch.from_numpy(a_np).to(dev)
        b_t = torch.from_numpy(b_np).to(dev)
        rec = ntt_inverse_torch(ntt_forward_torch(a_t))
        assert torch.equal(a_t, rec), f"NTT roundtrip mismatch on {dev}"

        prod_ntt = poly_mul_ntt_torch(a_t[:2], b_t[:2]).cpu().numpy()
        # Direct cyclic schoolbook convolution check for first 2 polynomials
        for idx in range(2):
            expected = np.zeros(KYBER_N, dtype=np.int64)
            for i in range(KYBER_N):
                for j in range(KYBER_N):
                    expected[(i + j) % KYBER_N] = (expected[(i + j) % KYBER_N] + a_np[idx, i] * b_np[idx, j]) % KYBER_Q
            assert np.array_equal(prod_ntt[idx], expected)
