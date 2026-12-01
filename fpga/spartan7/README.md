# Xilinx Spartan-7 FPGA Target (`XC7S50` / Arty S7)

When hardware becomes available, use these files in **AMD Vivado** to synthesize, place-and-route, and measure resource utilization (LUT, FF, DSP48E1, BRAM36) and Fmax for `trishul_soc_top`.

## Quick Vivado Batch Flow
```powershell
vivado -mode batch -source fpga/spartan7/synth_spartan7.tcl
```

## Expected Key Resource Mapping on Spartan-7
- `trishul_rv32i_core`: ~450–650 LUTs, 32×32 register file (LUTRAM or FFs)
- `bram[0:1023]`: 1 × RAMB36E1 (4 KB single-port BRAM)
- `mod_arith` Barrett multiplier (`24×13` + `13×12`): 2 × DSP48E1 slices
- `hft_order_risk_engine`: Multiplier-free shift-add Q16.16 EMAs + comparators (~250 LUTs)
