# TRISHUL — Day 001
## Parameterized Synchronous Counter (HFT Cycle Timestamper & PQC Constant-Time Watchdog)

### Why This Solves a Billion-Dollar ECE / VLSI Problem

Even a "simple" synchronous counter is a mission-critical silicon block across your domains:

1. **HFT Quantitative Trading ($10B+ Ultra-Low-Latency Infrastructure):**
   - Software stacks (`NIC -> Kernel -> User-Space`) suffer `10–50 µs` of OS scheduling jitter.
   - An FPGA/ASIC hardware cycle counter at `100 MHz` (`10 ns/cycle`) stamps every market tick and measures exact **tick-to-trade latency** with **zero (`0.0 ns`) jitter**.
2. **White-Hat Cybersecurity & Post-Quantum Cryptography ($20B+ Quantum-Safe Hardware):**
   - Cryptographic accelerators (ML-KEM / Kyber NTT) must execute in **constant time** regardless of secret key bits.
   - A hardware cycle counter acts as a **constant-time watchdog** (verifying `cycles == CONST`) so white-hat timing side-channel tests confirm **zero leakage**.
3. **VLSI & Cadence Virtuoso Fundamentals Mastered Today:**
   - Active-low synchronous reset (`!rst_n`), priority control (`reset/clear > load > enable > hold`), overflow combinational lookahead (`&count && en`), and bit-width parameterization (`WIDTH = 8, 32, 64`).

---

### Files in Day 001 (100% Standalone)

- [`param_counter.sv`](./param_counter.sv) — Parameterized synchronous counter RTL
- [`tb_param_counter.sv`](./tb_param_counter.sv) — Self-checking testbench printing a cycle-by-cycle truth table & dumping `tb_param_counter.vcd`
- [`day1_golden_and_gpu_check.py`](./day1_golden_and_gpu_check.py) — Python golden model + PyTorch CUDA (RTX / Colab T4) hardware vs software jitter model
- [`run_day1.ps1`](./run_day1.ps1) — One-command Day 001 runner

---

### How to Run & Check Your Output Properly

**Option 1 — Interactive Verification & Waveform Dashboard (Recommended):**
```powershell
python run_dashboard.py
```
Opens `http://127.0.0.1:8050` in your browser with:
- Live **digital timing waveform** parsed directly from `tb_param_counter.vcd`
- Cycle-by-cycle **truth table** (`rst_n`, `en`, `load`, `clear`, `count`, `overflow`)
- One-click buttons for `pytest -v` and RTX / Colab T4 GPU CUDA benchmarks

**Option 2 — Terminal + GTKWave:**
```powershell
cd day-by-day/day-001-counter
.\run_day1.ps1
```

**What to verify in the output:**
1. **RTL Truth Table:** Confirm `count` transitions `0 -> 5 -> hold(5) -> load(254) -> 255 (overflow=1) -> wrap(0) -> clear(0)` and ends with `PASS: tb_param_counter all checks passed!`.
2. **Waveform Inspection (Optional Visual Check):**
   ```powershell
   gtkwave tb_param_counter.vcd
   ```
   Add signals `clk`, `rst_n`, `en`, `load`, `clear`, `count[7:0]`, and `overflow` to see every rising-edge update.
3. **Python / GPU Scorecard:** Confirm `hw_jitter_ns_std == 0.0` and `pqc_timing_leakage_std_cycles == 0.0` vs software tail jitter (`sw_latency_ns_p99`).
