# TRISHUL — Day 002
## Unified RISC-V + PQC + HFT SoC & GPU CUDA Baseline

- **Date:** 2026-12-01
- **Domains:** RISC-V RV32I · Post-Quantum Cryptography (ML-KEM/Kyber) · HFT Quant & Pre-Trade Risk · GPU CUDA (RTX 4050 / Colab T4) · Spartan-7 FPGA & Cadence Virtuoso Prep

### Engineering Summary
1. **RISC-V Processor (`rtl/riscv/trishul_rv32i_core.sv`, `trishul_soc_top.sv`):**
   - Synthesizable multi-cycle RV32I core with unified 32-bit BRAM/MMIO bus booting machine-code firmware (`sw/riscv_programs/trishul_firmware.hex`).
2. **Cybersecurity PQC Accelerator (`rtl/crypto/`):**
   - Constant-time Barrett modular arithmetic (`q = 3329`), reconfigurable Cooley-Tukey / Gentleman-Sande NTT butterfly (`2` clock cycles invariant), and Galois LFSR + MISR BIST engine.
3. **HFT Quant & Pre-Trade Risk Engine (`rtl/hft/hft_order_risk_engine.sv`):**
   - Single-cycle deterministic Q16.16 fixed-point dual-EMA crossover + hardware risk firewall (auth/kill-switch, max order qty, position limit, price collar).
4. **GPU CUDA Acceleration (`gpu/`, `notebooks/TRISHUL_T4_GPU_Lab.ipynb`):**
   - Observed on **NVIDIA GeForce RTX 4050 Laptop GPU** (and Google Colab T4 compatible):
     - Batched 256-pt Kyber NTT (`8,192` polynomials): `90.918 ms` GPU vs `476.145 ms` CPU (**5.24× speedup**, **184.53 M butterflies/sec**).
     - Monte Carlo VaR (`500,000` paths): `96.171 ms` GPU vs `1383.434 ms` CPU (**14.39× speedup**).
5. **Verification:**
   - `pytest -v`: **10/10 passed** (including all 4 `iverilog -g2012` RTL testbenches + end-to-end SoC execution: `cycles=346 insns=88 BIST=0xf62f668a`).
