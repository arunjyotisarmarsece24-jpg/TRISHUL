# 🔱 TRISHUL

## Trusted Reconfigurable Integrated Security Hardware Unit for Lattice Cryptography, RISC-V, HFT Quant & GPU Acceleration

> **A full-stack, hardware-to-GPU engineering architecture uniting a synthesizable RISC-V (`RV32I`) SoC, Post-Quantum Cryptography (ML-KEM / Kyber `q=3329` NTT), Ultra-Low-Latency HFT Quant Pre-Trade Risk Hardware, PyTorch CUDA Acceleration (RTX / Google Colab T4), Xilinx Spartan-7 FPGA scripts, and Cadence Virtuoso custom-IC readiness.**

---

## Live RTL Waveform, Q16.16 Saturation & Latency Telemetry

![TRISHUL Live Telemetry](docs/images/trishul_live_telemetry.gif)

---

## Day-by-Day Learning & Build Track (Start Here!)

Rather than tackling the entire SoC on Day 1, TRISHUL is organized into a **30-Day Billion-Dollar ECE / VLSI Engineering Curriculum** ([`day-by-day/README.md`](./day-by-day/README.md)) — solving **one module per day** across HFT Quant, Cybersecurity/PQC, RISC-V, GPU CUDA (RTX / Colab T4), Spartan-7 FPGA, and Cadence Virtuoso:

- **Day 001 ([`day-by-day/day-001-counter/`](./day-by-day/day-001-counter/)):** Parameterized Synchronous Counter (`10 ns` HFT Timestamper & PQC Constant-Time Watchdog)
- **Day 002 ([`day-by-day/day-002-q16-fixed-point/`](./day-by-day/day-002-q16-fixed-point/)):** Constant-Time Signed `Q16.16` Fixed-Point RNE & Symmetric Saturation ALU (`1011/1011` RTL checks + RTX 4050 SQNR `95.09 dB`)
  ```powershell
  # Option A: Interactive Web Dashboard (live VCD waveform + truth table + GPU & pytest runner)
  python run_dashboard.py

  # Option B: Terminal check for Day 002
  cd day-by-day/day-002-q16-fixed-point
  .\run_day2.ps1
  ```
- **Target Reference Blueprint:** Top-level [`rtl/`](./rtl/), [`sw/`](./sw/), [`gpu/`](./gpu/), [`fpga/`](./fpga/), and [`asic_virtuoso/`](./asic_virtuoso/) hold the verified target architecture you will assemble piece-by-piece across Days 2–30.

---

## System Architecture (Day 30 Target)

```text
                    +------------------------------------------+
                    |        TRISHUL RV32I Processor Core      |
                    |   (rtl/riscv/trishul_rv32i_core.sv)      |
                    +--------------------+---------------------+
                                         | 32-bit Unified MMIO Bus
         +-------------------------------+-------------------------------+
         |                               |                               |
         v                               v                               v
+-------------------+         +---------------------+         +-----------------------+
|  Cybersecurity    |         |  HFT Quant & Risk   |         |  System / BIST / RO   |
|  PQC NTT (q=3329) |         |  Q16.16 Dual-EMA +  |         |  Cycle Counter +      |
|  CT/GS Butterfly  |         |  4-Gate Risk Guard  |         |  Galois LFSR + MISR   |
+-------------------+         +---------------------+         +-----------------------+
         ^                               ^                               ^
         | Bit-Exact Golden Vectors      | Fixed-Point Parity            | Analog Entropy Target
         +-------------------------------+-------------------------------+
                                         |
         +-------------------------------+-------------------------------+
         |                               |                               |
         v                               v                               v
+-------------------+         +---------------------+         +-----------------------+
|  GPU CUDA Engine  |         |  Xilinx Spartan-7   |         |  Cadence Virtuoso     |
|  RTX 4050 / T4    |         |  Vivado XDC + TCL   |         |  Spectre RO-TRNG /    |
|  Batched NTT &    |         |  (XC7S50 Target)    |         |  6T SRAM / ASIC Flow  |
|  Monte Carlo VaR  |         +---------------------+         +-----------------------+
+-------------------+
```

---

## Verified Capabilities (No Physical Board Required Today)

Even without physical FPGA hardware yet, **100% of the RTL, RISC-V firmware, PQC, HFT, and GPU CUDA stack runs and self-checks automatically**:

| Domain | Module / Artifact | Verification & Observed Results |
| :--- | :--- | :--- |
| **RISC-V SoC** | [`rtl/riscv/trishul_rv32i_core.sv`](./rtl/riscv/trishul_rv32i_core.sv) & [`trishul_soc_top.sv`](./rtl/riscv/trishul_soc_top.sv) | Boots RV32I machine code (`trishul_firmware.hex`), drives PQC + HFT MMIO, passes in **346 cycles / 88 insns** (`BIST=0xf62f668a`) |
| **Cybersecurity / PQC** | [`rtl/crypto/mod_arith.sv`](./rtl/crypto/mod_arith.sv), [`ntt_butterfly.sv`](./rtl/crypto/ntt_butterfly.sv), [`lfsr_trng_bist.sv`](./rtl/crypto/lfsr_trng_bist.sv) | Constant-time 2-cycle CT/GS NTT butterfly (`q=3329`, Barrett `mu=5039`) + MISR BIST (`iverilog -g2012` PASS) |
| **HFT Quant & Risk** | [`rtl/hft/hft_order_risk_engine.sv`](./rtl/hft/hft_order_risk_engine.sv) | 1-cycle Q16.16 dual-EMA crossover + 4-gate pre-trade firewall (auth/kill, qty, pos, price collar) |
| **GPU CUDA (PQC)** | [`gpu/pqc_ntt_gpu.py`](./gpu/pqc_ntt_gpu.py) | On **RTX 4050**: `8,192` × 256-pt NTT+INTT in **90.918 ms** vs `476.145 ms` CPU (**5.24× speedup**, **184.53 M butterflies/s**) |
| **GPU CUDA (HFT)** | [`gpu/hft_quant_gpu.py`](./gpu/hft_quant_gpu.py) | On **RTX 4050**: `500,000`-path Monte Carlo VaR99/CVaR in **96.171 ms** vs `1383.434 ms` CPU (**14.39× speedup**) |
| **Google Colab T4** | [`notebooks/TRISHUL_T4_GPU_Lab.ipynb`](./notebooks/TRISHUL_T4_GPU_Lab.ipynb) | Ready-to-run T4 GPU + `iverilog` simulation notebook |
| **FPGA & Virtuoso** | [`fpga/spartan7/`](./fpga/spartan7/) & [`asic_virtuoso/`](./asic_virtuoso/) | Vivado `XC7S50` synthesis TCL/XDC + Cadence Spectre ring-oscillator TRNG & 6T SRAM/PUF roadmap |

---

## Quickstart

### 1. Run Full Verification Suite (RTL via `iverilog` + Python + GPU CUDA)
```powershell
pip install -r requirements.txt
pytest -v
```

### 2. Run GPU CUDA Benchmarks (Local RTX GPU or Google Colab T4)
```powershell
python -m gpu.run_benchmarks
```

### 3. Daily Milestone Workflow (Scaffold + Verify + Push to GitHub)
```powershell
python scripts/new_day.py my-next-feature --title "Pipelined Kyber PolyMul"
.\scripts\daily_push.ps1 -Message "feat(day-003): add pipelined Kyber PolyMul"
```

---

## Repository Structure

- [`rtl/`](./rtl/) — Synthesizable SystemVerilog (`common/`, `crypto/`, `hft/`, `riscv/`, `tb/`)
- [`sw/`](./sw/) — RV32I mini-assembler & firmware (`gen_trishul_firmware.py`, `trishul_firmware.hex`)
- [`gpu/`](./gpu/) — PyTorch CUDA engines for PQC NTT and HFT Quant backtesting & VaR
- [`notebooks/`](./notebooks/) — Google Colab T4 GPU lab notebook
- [`fpga/spartan7/`](./fpga/spartan7/) — Xilinx Vivado synthesis TCL & constraints template
- [`asic_virtuoso/`](./asic_virtuoso/) — Cadence Virtuoso / Spectre mixed-signal & physical IC roadmap
- [`day-by-day/`](./day-by-day/) — Daily engineering artifacts and verification logs
- [`scripts/`](./scripts/) — Daily scaffolding and automated verify-commit-push tools
- [`tests/`](./tests/) — Automated `pytest` suite (also run on GitHub Actions CI)
