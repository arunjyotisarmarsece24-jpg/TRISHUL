# 🔱 TRISHUL Roadmap

## Vision
Build a resume-grade, reproducible research platform dividing every domain into **focused daily verified increments**:
**RTL Simulation → White-Hat Security & PQC/NTT → Neuromorphic SNN → Quantum/QKD → HFT Quant → RISC-V SoC → GPU CUDA (RTX / Colab T4) → Xilinx Spartan-7 FPGA → Cadence Virtuoso / GDSII**

See [`day-by-day/README.md`](./day-by-day/README.md) for the complete 30-day step-by-day schedule and daily output verification criteria.

---

## Multi-Domain Pillars

1. **Post-Quantum Cryptography & Quantum Computation (`NTT`, `ML-KEM`, `Keccak`, `QKD`):**
   - Constant-time Barrett modular arithmetic & 256-pt NTT (`q = 3329`)
   - Keccak/SHAKE256, ML-KEM-768 KeyGen/Encaps/Decaps, and QKD Privacy Amplification (NTT-Toeplitz)
2. **White-Hat Hardware Security:**
   - Red-team attack benches (timing side-channel, DPA power correlation, fault/glitch, packet spoofing)
   - Blue-team defenses (constant-time pipelines, 1st-order masking, LFSR/RO-TRNG, Arbiter PUF, MISR BIST)
3. **HFT Quantitative Finance:**
   - `10 ns` cycle timestamper, Q16.16 multiplier-free dual-EMA alpha, 4-gate pre-trade risk firewall, GPU Monte Carlo VaR
4. **Neuromorphic Computing:**
   - Hardware Leaky Integrate-and-Fire (LIF) Spiking Neural Network for low-power anomaly & quote-stuffing detection
5. **RISC-V SoC + GPU CUDA (RTX / T4) + Spartan-7 + Cadence Virtuoso:**
   - RV32I controller + MMIO/custom opcodes → PyTorch CUDA co-verification → Vivado Spartan-7 → Cadence Virtuoso analog/SRAM/GDSII
