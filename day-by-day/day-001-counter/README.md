# TRISHUL — Day 001
## Parameterized Counter

### Objective

Establish the first complete RTL development cycle of TRISHUL by designing, verifying, and documenting a reusable parameterized synchronous counter.

This is the first small hardware artifact through which the TRISHUL development methodology will be tested:

```text
Specification
      ↓
RTL
      ↓
Testbench
      ↓
Simulation
      ↓
Verification
      ↓
Synthesis
      ↓
Measurement
      ↓
Documentation
```

### Completed Implementation & Verification
- **RTL:** [`rtl/common/param_counter.sv`](../../rtl/common/param_counter.sv) (reused across the SoC cycle timer)
- **Testbench:** [`tb_param_counter.sv`](./tb_param_counter.sv)
- **Verified Checks:** Synchronous active-low reset, count enable, hold when disabled, parallel load (`254`), overflow assertion at `255`, wrap-around (`255 -> 0`), and synchronous clear.
- **Simulation:** `PASS: tb_param_counter all checks passed!` via `iverilog -g2012 -Wall` & `vvp`.
