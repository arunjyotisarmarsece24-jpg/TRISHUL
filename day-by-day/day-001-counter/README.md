# TRISHUL — Day 001
## Parameterized Synchronous Counter (HFT Cycle Timestamper & PQC Constant-Time Watchdog)

### Why This Solves a Billion-Dollar ECE / VLSI Problem

Even a "simple" synchronous counter is a mission-critical silicon block in two billion-dollar industries:

1. **HFT Quantitative Trading ($10B+ Ultra-Low-Latency Infrastructure):**
   - Software stacks (`NIC -> Kernel -> User-Space`) suffer `10–50 µs` of OS scheduling jitter.
   - An FPGA/ASIC hardware cycle counter running at `100 MHz` (`10 ns/cycle`) stamps every incoming market tick and measures exact **tick-to-trade latency** with **zero (`0.0 ns`) jitter**.
2. **Cybersecurity & Post-Quantum Cryptography ($20B+ Quantum-Safe Hardware):**
   - Cryptographic accelerators (ML-KEM / Kyber NTT) must execute in **constant time** regardless of secret key bits.
   - A hardware cycle counter acts as a **constant-time watchdog** (verifying `cycles == CONST`) so timing side-channel attacks leak **zero bits**.
3. **VLSI & Cadence Virtuoso Fundamentals Mastered Today:**
   - Active-low synchronous reset (`!rst_n`) vs asynchronous reset tradeoffs
   - Priority muxing (`reset/clear > load > enable > hold`)
   - Overflow detection (`&count && en`) and bit-width parameterization (`WIDTH = 8, 32, 64`)

---

### Files in Day 001 (100% Standalone)

- [`param_counter.sv`](./param_counter.sv) — Parameterized synchronous counter RTL
- [`tb_param_counter.sv`](./tb_param_counter.sv) — Self-checking SystemVerilog testbench (reset, count, hold, parallel load, overflow, wrap-around, clear)
- [`day1_golden_and_gpu_check.py`](./day1_golden_and_gpu_check.py) — Python golden model + PyTorch CUDA (RTX / Colab T4) hardware vs software jitter model
- [`run_day1.ps1`](./run_day1.ps1) — One-command Day 001 verification script

---

### How to Run Day 001 Today

```powershell
cd day-by-day/day-001-counter
.\run_day1.ps1
```

### Expected Output
- `PASS: tb_param_counter all checks passed!` (`iverilog -g2012 -Wall`)
- `PASS: Day 001 Python/GPU verification complete!`
