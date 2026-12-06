# 🔱 TRISHUL — Complete 30-Day Step-by-Step ECE / VLSI Master Plan

> **Rule of TRISHUL:** Build **one verified block per day** (never everything all at once). Every single day includes **exact output checks** (RTL truth-table + GTKWave `.vcd` waveform + Python/GPU golden parity) so you can verify your work 100% on your laptop or Google Colab T4 without physical hardware yet.

---

## How All Domains Unite Into One Billion-Dollar Silicon Architecture

| Domain | Billion-Dollar Problem | How Your ECE / VLSI Hardware Solves It |
| :--- | :--- | :--- |
| **1. Post-Quantum & Quantum Computation (NTT + ML-KEM + QKD)** | Quantum computers (Shor/Grover) break RSA/ECC. Real-time links need quantum-safe key exchange and QKD post-processing. | **NTT Butterfly & 256-pt PolyMul (`q=3329`)**, **Keccak/SHAKE256**, **ML-KEM-768 KeyGen/Encaps/Decaps**, **QKD Privacy Amplification (NTT-Toeplitz)**, plus **GPU quantum-threat simulator**. |
| **2. White-Hat Hardware Security (Red-Team vs Blue-Team)** | Hackers exploit timing channels, power glitches (DPA/FI), spoofed packets, and hardware Trojans. | **White-hat attack benches** (timing/power/glitch/spoof attacks) paired with **constant-time RTL, 1st-order arithmetic masking, LFSR/RO-TRNG, PUF, and MISR BIST**. *(Also supports ML-DSA/SHA3 cryptographic provenance attestation).* |
| **3. HFT Quantitative Finance ($10B+ Low-Latency Trading)** | Software stacks suffer `10–50 µs` OS jitter and "fat-finger" order risks. | **1-cycle (`10 ns` @ 100 MHz) hardware timestamper**, **Q16.16 dual-EMA alpha filter**, **4-gate pre-trade risk firewall**, and **GPU Monte Carlo VaR**. |
| **4. Neuromorphic Hardware (Spiking Neural Networks)** | Conventional CPUs waste power polling idle streams and miss sub-microsecond intrusion/quote-stuffing patterns. | **Event-driven Leaky Integrate-and-Fire (LIF) SNN core in RTL + GPU** detecting **HFT spoofing & cyber anomalies** in real time via spikes. |
| **5. RISC-V (`RV32I`) SoC + GPU T4 + Spartan-7 + Cadence Virtuoso** | Control firmware + massive parallel verification + FPGA prototyping + custom silicon signoff. | **RV32I CPU** orchestrating all MMIO engines → **PyTorch CUDA (RTX / Colab T4)** golden co-verification → **Vivado Spartan-7** → **Cadence Virtuoso RO-TRNG, 6T SRAM & GDSII**. |

---

## Step-by-Step 30-Day Schedule (With Daily Output Checks)

### Week 1 — Core VLSI Primitives & White-Hat Foundations
- **Day 001 (`day-001-counter/`) — DONE TODAY:** Parameterized Synchronous Counter (`10 ns` HFT Timestamper & Constant-Time PQC Watchdog)
  - *Check Output:* Cycle-by-cycle RTL table (`clk, rst_n, en, load, clear, count, overflow`) + GTKWave `tb_param_counter.vcd` + GPU jitter scorecard
- **Day 002 (`day-002-q16-fixed-point/`) — DONE:** Fixed-Point `Q16.16` Arithmetic & Symmetric Saturation ALU (Convergent RNE + `INT32_MIN` ABS Guard)
  - *Check Output:* Exact bit-vector comparison against Python golden (11 directed + 1,000 random SV checks) + GTKWave `tb_q16_16_alu.vcd` + GPU 1M-sample SQNR audit
- **Day 003 (`day-003-hft-risk-firewall/`) — DONE:** Single-Cycle HFT Pre-Trade Risk Firewall (Auth/Kill, Max Qty, Position Limit, Price Collar)
  - *Check Output:* 8 directed scenarios + 1,000 random SV checks (`ALLOW` vs `REJECT` reason bitmask `[3:0]`) + GTKWave `tb_hft_risk_firewall.vcd` + GPU batch parity audit
- **Day 004:** Multiplier-Free Dual-EMA Alpha Filter (`>>> 2`, `>>> 4` shift-add HFT signal generator)
  - *Check Output:* Bit-exact `fast_ema_q16`, `slow_ema_q16`, and `BUY/SELL/HOLD` vs Python golden model
- **Day 005:** Modular Adder & Subtractor (`q = 3329` for ML-KEM / NTT)
  - *Check Output:* 1,000 randomized boundary checks `(a±b) mod 3329` with zero overflow
- **Day 006:** Constant-Time Barrett Modular Multiplier (`mu = 5039`, division-free)
  - *Check Output:* Exhaustive corner pairs `(3328×3328)` + constant-cycle timing proof
- **Day 007:** Galois LFSR Entropy Whitener & MISR BIST Fault Signature Engine
  - *Check Output:* Deterministic 32-bit BIST signature & injected bit-flip fault detection

### Week 2 — NTT, Full Quantum Security, White-Hat Attacks & Neuromorphic SNN
- **Day 008:** Reconfigurable Cooley-Tukey / Gentleman-Sande **NTT Butterfly** (`2`-cycle constant-time)
  - *Check Output:* Forward & inverse butterfly parity + white-hat timing-attack variance check (`std == 0.0`)
- **Day 009:** Full **256-Point Hardware NTT Engine** (Twiddle ROM + Ping-Pong BRAM + Bit-Reverse FSM)
  - *Check Output:* Full 256-coeff `INTT(NTT(poly)) == poly` in RTL simulation
- **Day 010:** **Keccak-f[1600] / SHAKE256** Hardware Core (for ML-KEM XOF & SHA3 Provenance/NFT Hashing)
  - *Check Output:* Exact match against NIST FIPS 202 / Python `hashlib.shake_256` test vectors
- **Day 011:** **Full ML-KEM-768** Pipeline (CBD Sampler + Compress/Decompress + `KeyGen/Encaps/Decaps` + AES-256-GCM Order Seal)
  - *Check Output:* Alice & Bob derive identical 256-bit shared key & decrypt authenticated HFT packet
- **Day 012:** **White-Hat Side-Channel & Fault Lab** (Simulated Timing/DPA Leakage + 1st-Order Arithmetic Masking + Glitch Alarm)
  - *Check Output:* Unmasked vs Masked Hamming-weight leakage correlation drop + BIST tamper zeroization
- **Day 013:** **Neuromorphic LIF Spiking Neural Network (SNN) Core** in RTL + Python (Cyber Intrusion & HFT Spoof Detector)
  - *Check Output:* Membrane potential `V[t]` trace & spike accuracy on normal vs quote-stuffing / attack bursts
- **Day 014:** **Quantum Computation & QKD Lab** on GPU (Grover/Shor Security Estimator + BB84 Sifting + NTT-Toeplitz Privacy Amplification)
  - *Check Output:* Quantum bit-error rate (QBER), extracted secure key rate, and `O(N log N)` Toeplitz speedup

### Week 3 — GPU CUDA (RTX / Colab T4) & RISC-V (`RV32I`) SoC
- **Day 015:** GPU CUDA (Colab T4 / RTX) Batched 256-pt NTT + PolyMul Benchmark
  - *Check Output:* Speedup (`×`), butterflies/sec, and `torch.equal == True` vs CPU/RTL
- **Day 016:** GPU CUDA HFT Order-Book Sweep + 500k-Path Monte Carlo VaR + Neuromorphic Batch Inference
  - *Check Output:* VaR 99%, CVaR, Sharpe ratio, and GPU vs CPU timing report
- **Day 017:** RISC-V `RV32I` Register File (`x0=0`) & Instruction/Immediate Decoder
  - *Check Output:* Decoder unit testbench verifying R/I/S/B/U/J formats
- **Day 018:** RISC-V `RV32I` ALU + Branch Unit + Multi-Cycle Control FSM + 4 KB BRAM
  - *Check Output:* Basic RV32I arithmetic/branch/memory test program passes
- **Day 019:** Unified MMIO SoC Bus (`Sys/BIST`, `NTT/PQC`, `HFT Risk`, `Neuromorphic SNN`)
  - *Check Output:* RV32I firmware reads/writes all 4 peripheral blocks cleanly
- **Day 020:** Custom RISC-V `CUSTOM-0` Accelerator Opcode + White-Hat Spoofed-Packet Penetration Test
  - *Check Output:* Blue-team SoC blocks unauthenticated/malformed attack packet and logs tamper alert
- **Day 021:** Full SoC + CI Integration Signoff (`pytest` + GitHub Actions)
  - *Check Output:* Green CI run across all RTL testbenches + Python/GPU tests

### Week 4 — Xilinx Spartan-7 FPGA & Cadence Virtuoso Custom IC / GDSII
- **Day 022:** Xilinx Spartan-7 XDC Constraints & 100 MHz Clocking Plan
- **Day 023:** Vivado Synthesis, LUT/FF/DSP48/BRAM Utilization & Timing Closure
- **Day 024:** UART/SPI Host Telemetry Bridge for Live FPGA Hardware-in-the-Loop
- **Day 025:** Cadence Virtuoso — 5-Stage Ring Oscillator TRNG (Spectre Transient & Phase Jitter)
- **Day 026:** Current-Starved RO-TRNG PVT Corners (`TT/FF/SS`) & Monte Carlo Mismatch
- **Day 027:** 6T SRAM Cell & Arbiter PUF Schematic + Static Noise Margin (SNM) in Virtuoso
- **Day 028:** Custom 6T SRAM Twiddle Array Layout, DRC & LVS in Virtuoso
- **Day 029:** OpenLane / Cadence Genus RTL-to-GDSII Synthesis & Static Timing Analysis (STA)
- **Day 030:** Full-Chip Signoff, DPA/Power Report & Resume Portfolio Release
