# 🔱 TRISHUL — 30-Day Billion-Dollar ECE / VLSI Engineering Plan

> **Rule of TRISHUL:** Do **one focused day at a time** — never everything at once. Every day solves one concrete piece of a billion-dollar hardware problem from **RTL → Simulation → GPU Co-Verification → FPGA → Cadence Virtuoso / ASIC**, and finishes with a clean daily GitHub commit.

---

## First: The Billion-Dollar Industry Problems an ECE/VLSI Engineer Solves

| Industry & Market Scale | The Billion-Dollar Problem | How an ECE / VLSI Engineer Solves It End-to-End |
| :--- | :--- | :--- |
| **1. High-Frequency Trading (HFT) & Market Infrastructure** ($10B+ / yr alpha & compliance) | Software trading stacks take `10–50 µs` over OS/NICs. In electronic markets, **nanoseconds decide who gets filled** — and one runaway bug ("fat-finger" order) can wipe out $400M+ in minutes (SEC Rule 15c3-5). | Build deterministic **1-cycle (`10 ns` @ 100 MHz) hardware timestampers**, multiplier-free **Q16.16 fixed-point alpha filters**, and **hardware pre-trade risk firewalls** directly in FPGA/ASIC RTL. |
| **2. Cybersecurity & Post-Quantum Cryptography (PQC)** ($20B+ global quantum-safe migration) | Quantum computers (Shor's algorithm) break RSA/ECC. Software PQC is too slow for line-rate TLS/trading links and leaks secret keys through **cache/branch timing side channels**. | Design **constant-time Barrett modular multipliers & NTT butterflies** (`q = 3329`, ML-KEM/Kyber), hardware **LFSR/RO-TRNG entropy sources**, **PUF device keys**, and **BIST** fault detectors. |
| **3. Custom RISC-V SoCs & SmartNIC / DPU Control Planes** | Fixed-function ASICs lack flexibility when exchange protocols or crypto standards evolve. | Pair a bare-metal **RISC-V (`RV32I`) processor** with MMIO / custom-ISA cryptographic and HFT accelerators so firmware can reconfigure risk limits and key schedules on the fly. |
| **4. GPU CUDA (RTX / Google Colab T4) Co-Verification & Quant Research** | Before buying an FPGA or taping out silicon, you need **millions of parallel test vectors**, strategy backtests, and Monte Carlo risk simulations. | Use **PyTorch CUDA** (local RTX GPU or free **Google Colab T4**) for **batched NTT throughput**, **strategy parameter sweeps**, and **Monte Carlo VaR** that verify bit-exact parity against RTL. |
| **5. FPGA (Spartan-7) → Cadence Virtuoso / ASIC GDSII** | RTL simulation alone doesn't prove Fmax, power, area, PVT corners, or analog entropy quality. | Synthesize on **Xilinx Spartan-7 (Vivado)**, then design analog/mixed-signal **Ring-Oscillator TRNGs, Arbiter PUFs, and 6T SRAM arrays in Cadence Virtuoso** for full-chip GDSII. |

---

## Day-by-Day Roadmap (Days 1–30)

> **Note:** The top-level `rtl/`, `gpu/`, `sw/`, `fpga/`, and `asic_virtuoso/` folders in this repo serve as the **Target Reference Blueprint**. In `day-by-day/`, we build and master **one module per day from scratch**:

### Week 1 — VLSI Core Primitives for HFT & Cybersecurity
- **Day 001 (`day-001-counter/`) — DONE TODAY:** Parameterized Synchronous Counter (`10 ns` HFT Cycle Timestamper & PQC Constant-Time Latency Watchdog) + `iverilog` TB + Python/GPU Check
- **Day 002:** Fixed-Point `Q16.16` Arithmetic & Overflow Saturation Unit (HFT Price/Size Precision without Floating-Point Area)
- **Day 003:** Single-Cycle HFT Pre-Trade Risk Firewall (Max Qty, Position Limit, Price Collar, Auth/Kill Gate)
- **Day 004:** Multiplier-Free Dual-EMA Alpha Filter (`>>> 2`, `>>> 4` Shift-Add Pipeline)
- **Day 005:** Modular Adder & Subtractor (`q = 3329` for ML-KEM / CRYSTALS-Kyber)
- **Day 006:** Constant-Time Barrett Modular Multiplier (`mu = 5039`, division-free DSP48E1 datapath)
- **Day 007:** 32-bit Galois LFSR Entropy Whitener & MISR BIST Signature Checker

### Week 2 — Accelerators & GPU CUDA (T4 / RTX) Co-Verification
- **Day 008:** Reconfigurable Cooley-Tukey / Gentleman-Sande NTT Butterfly (`2`-cycle constant-time pipeline)
- **Day 009:** Bit-Reversal Address Generator & Dual-Port BRAM Twiddle ROM
- **Day 010:** Google Colab T4 / RTX CUDA Batched 256-pt Kyber NTT Golden Model & Benchmark
- **Day 011:** GPU CUDA HFT Order-Book Imbalance Sweep & 500k-Path Monte Carlo VaR
- **Day 012:** 256-Point Polynomial Multiplier Integration & Timing Side-Channel Audit
- **Day 013:** Streaming Binary Market-Feed (ITCH-style) Packet Parser FSM
- **Day 014:** Crypto-Authenticated HFT Order Gate (PQC Session Auth + Pre-Trade Risk Fusion)

### Week 3 — Custom RISC-V (`RV32I`) Processor & SoC Integration
- **Day 015:** `RV32I` Register File (`x0` hardwired zero) & Immediate Generator
- **Day 016:** `RV32I` ALU & Signed/Unsigned Branch Comparator
- **Day 017:** Multi-Cycle Fetch / Execute / Memory FSM & 4 KB BRAM
- **Day 018:** 32-bit MMIO Bus Decoder (`0x1000` Sys/BIST, `0x2000` PQC, `0x3000` HFT)
- **Day 019:** Python `RV32I` Mini-Assembler & Bare-Metal Firmware
- **Day 020:** Custom RISC-V `CUSTOM-0` Instruction Extension (1-cycle accelerator dispatch)
- **Day 021:** End-to-End SoC Verification & GitHub Actions CI Signoff

### Week 4 — Xilinx Spartan-7 FPGA & Cadence Virtuoso ASIC Flow
- **Day 022:** Spartan-7 XDC Constraints & 100 MHz Clocking Plan
- **Day 023:** Vivado Non-Project Synthesis, LUT/FF/DSP48/BRAM & Fmax Optimization
- **Day 024:** UART/SPI Host Telemetry Bridge for Live FPGA Hardware-in-the-Loop
- **Day 025:** Cadence Virtuoso — 5-Stage Ring Oscillator TRNG (Spectre Transient & Jitter)
- **Day 026:** Current-Starved RO-TRNG PVT Corners (`TT/FF/SS`) & Monte Carlo Mismatch
- **Day 027:** 6T SRAM Cell & Arbiter PUF Schematic + Static Noise Margin (SNM) in Virtuoso
- **Day 028:** Custom 6T SRAM Twiddle-Factor Array Layout, DRC & LVS in Virtuoso
- **Day 029:** OpenLane / Cadence Genus RTL-to-GDSII Synthesis & Static Timing Analysis (STA)
- **Day 030:** Final GDSII Signoff, Power/DPA Side-Channel Report & Resume Portfolio Release
