# 🔱 TRISHUL Roadmap

## Vision
Build a resume-grade, reproducible research platform spanning:
**RTL Simulation → RISC-V SoC → Cybersecurity (PQC) → HFT Quant → GPU CUDA (RTX / Colab T4) → Xilinx Spartan-7 FPGA → Cadence Virtuoso / ASIC GDSII**

---

## Phase Milestones

### Phase 1 — Digital RTL & RISC-V SoC Baseline (Completed)
- [x] Day 001: Parameterized synchronous counter (`param_counter.sv`) + `iverilog` self-checking testbench
- [x] Day 002: Synthesizable RV32I RISC-V core (`trishul_rv32i_core.sv`) + unified MMIO SoC (`trishul_soc_top.sv`)
- [x] Constant-time Barrett modular arithmetic & CT/GS NTT butterfly (`q = 3329`)
- [x] Single-cycle Q16.16 HFT dual-EMA alpha & 4-gate pre-trade risk firewall
- [x] Galois LFSR + MISR BIST signature checker + GitHub Actions CI

### Phase 2 — GPU Acceleration (RTX & Google Colab T4) (Active)
- [x] Batched 256-pt Kyber NTT on CUDA (`gpu/pqc_ntt_gpu.py`)
- [x] Vectorized HFT strategy sweep & 500k-path Monte Carlo VaR on CUDA (`gpu/hft_quant_gpu.py`)
- [x] Google Colab T4 notebook (`notebooks/TRISHUL_T4_GPU_Lab.ipynb`)
- [ ] Custom CUDA C++/Triton kernel for fused 256-pt NTT shared-memory stages & LOB order-book matching

### Phase 3 — Advanced Hardware Architecture (Daily Increments)
- [ ] Full 256-coefficient polynomial NTT memory-mapped SRAM bank & DMA for RV32I
- [ ] Masked / dual-rail side-channel countermeasure + SHAKE/Keccak sponge or AES-GCM order authentication
- [ ] ITCH/FIX binary market-feed parser + hardware tick-to-trade timestamping

### Phase 4 — Xilinx Spartan-7 FPGA Deployment
- [ ] Vivado synthesis & timing closure at 100 MHz (`fpga/spartan7/synth_spartan7.tcl`)
- [ ] UART / SPI host telemetry bridge + on-board BIST LED status on Spartan-7

### Phase 5 — Cadence Virtuoso & ASIC Flow
- [ ] Current-starved Ring Oscillator TRNG transient + PVT/Monte-Carlo jitter in Cadence Spectre
- [ ] Custom 6T SRAM twiddle-factor array & Arbiter PUF schematic/layout/DRC/LVS/PEX in Virtuoso
- [ ] RTL-to-GDSII physical design & signoff
