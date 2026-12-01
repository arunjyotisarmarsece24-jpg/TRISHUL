# Vivado Non-Project Batch Synthesis for TRISHUL SoC (Spartan-7 XC7S50)
set part_name "xc7s50csga324-1"
set out_dir "build/spartan7"
file mkdir $out_dir

read_verilog -sv [list \
    rtl/common/param_counter.sv \
    rtl/crypto/mod_arith.sv \
    rtl/crypto/ntt_butterfly.sv \
    rtl/crypto/lfsr_trng_bist.sv \
    rtl/hft/hft_order_risk_engine.sv \
    rtl/riscv/trishul_rv32i_core.sv \
    rtl/riscv/trishul_soc_top.sv \
]
read_xdc fpga/spartan7/trishul_spartan7.xdc

synth_design -top trishul_soc_top -part $part_name
report_utilization -file "$out_dir/utilization_synth.rpt"
report_timing_summary -file "$out_dir/timing_synth.rpt"
write_checkpoint -force "$out_dir/post_synth.dcp"
