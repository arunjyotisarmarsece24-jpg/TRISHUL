# Cadence Virtuoso & ASIC Physical Design Roadmap

TRISHUL bridges **SystemVerilog RTL** to **custom transistor-level & physical IC design** in **Cadence Virtuoso** (and open-source OpenLane/Sky130).

## Planned Cadence Virtuoso / Custom IC Milestones
1. **Current-Starved Ring Oscillator TRNG (`spice_templates/ring_oscillator_trng.scs`)**
   - Replace/augment deterministic LFSR seed with an analog jitter-based physical entropy source.
   - Simulate phase noise & transient jitter in **Cadence Spectre** across PVT corners (`TT/FF/SS`, `-40°C` to `125°C`, `VDD ±10%`) + Monte Carlo mismatch.
2. **Arbiter PUF / SRAM PUF Root-of-Trust**
   - Extract hardware-unique device key for authenticating HFT risk sessions (`auth_ok`) and sealing ML-KEM secret keys.
3. **Custom 6T SRAM Scratchpad for NTT Twiddle Factors**
   - 256×12-bit twiddle ROM/SRAM array: Schematic -> Layout -> DRC -> LVS -> PEX parasitic extraction.
4. **Barrett Modular Multiplier & Full-Adder Standard-Cell Characterization**
   - Energy-delay product (EDP) and side-channel power-trace uniformity (DPA resistance) analysis in Spectre.

## RTL-to-GDSII Checklist
- [x] Synthesizable, latch-free SystemVerilog (`rtl/`) verified in simulation
- [ ] Yosys / Cadence Genus synthesis netlist (`gpdk045` or `sky130`)
- [ ] Virtuoso Schematic & Layout for RO-TRNG & 6T SRAM macro
- [ ] Innovus / OpenLane PnR + DRC/LVS/STA signoff -> GDSII
