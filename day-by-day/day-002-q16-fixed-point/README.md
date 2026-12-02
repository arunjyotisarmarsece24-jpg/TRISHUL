# TRISHUL — Day 002
## Constant-Time Signed `Q16.16` Fixed-Point Arithmetic & Symmetric Saturation ALU

- **Date:** 2026-12-02
- **Domains:** HFT Quant / Post-Quantum Telemetry / VLSI Datapath Design

### Why This Solves a Real Silicon Problem

1. **Zero FPU Area & Deterministic 1-Cycle Latency:** HFT pre-trade risk firewalls and dual-EMA alpha filters cannot tolerate IEEE-754 floating-point denormal stalls or multi-cycle FPU pipelines.
2. **Symmetric Saturation Prevents Catastrophic Wraparound:** Standard 2's-complement wraparound turns `+32767.5 + 1.0` into `-32767.5` (flipping a buy limit or position sign!). `q16_16_alu.sv` clamps every overflow/underflow cleanly to `[Q_MIN, Q_MAX]` including the classic `ABS(0x80000000)` trap.
3. **Convergent Round-to-Nearest-Even (RNE):** Eliminates the `-0.5 LSB` DC bias introduced by naive right-shift truncation (`>>> 16`) across long HFT EMA accumulations.

### Files in Day 002 (100% Standalone)

- [`q16_16_alu.sv`](./q16_16_alu.sv) — Synthesizable SystemVerilog `Q16.16` ALU (`ADD`, `SUB`, `MUL`, `MAC`, `ABS`) with 64-bit intermediate datapath, RNE rounding, and symmetric saturation flags
- [`tb_q16_16_alu.sv`](./tb_q16_16_alu.sv) — Self-checking testbench with 10 directed corner traps + 1,000 PRNG checks dumping `tb_q16_16_alu.vcd`
- [`day2_golden_and_gpu_check.py`](./day2_golden_and_gpu_check.py) — Bit-exact Python golden reference + 1,000,000-sample PyTorch CUDA SQNR & DC bias audit
- [`run_day2.ps1`](./run_day2.ps1) — One-command Day 002 verification runner

### How to Verify

```powershell
cd day-by-day/day-002-q16-fixed-point
.\run_day2.ps1
```
