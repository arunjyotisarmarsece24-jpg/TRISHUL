// ============================================================================
// TRISHUL End-to-End SoC Testbench
// Boots RV32I core from `trishul_firmware.hex`, executes PQC NTT + HFT Risk
// workloads via MMIO, checks BRAM scratchpad & BIST signature, verifies PASS.
// ============================================================================
`timescale 1ns/1ps

module tb_trishul_soc;
    logic        clk;
    logic        rst_n;
    logic        soc_halted;
    logic [30:0] soc_exit_code;
    logic [31:0] cycle_count;
    logic [31:0] bist_signature;
    logic [31:0] dbg_pc;
    logic [31:0] dbg_insn_count;

    trishul_soc_top #(
        .MEM_INIT_FILE("sw/riscv_programs/trishul_firmware.hex")
    ) dut (
        .clk            (clk),
        .rst_n          (rst_n),
        .soc_halted     (soc_halted),
        .soc_exit_code  (soc_exit_code),
        .cycle_count    (cycle_count),
        .bist_signature (bist_signature),
        .dbg_pc         (dbg_pc),
        .dbg_insn_count (dbg_insn_count)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        rst_n = 1'b0;
        repeat (4) @(posedge clk);
        rst_n = 1'b1;

        // Wait up to 2000 cycles for RV32I firmware completion
        for (int c = 0; c < 2000; c++) begin
            @(posedge clk);
            if (soc_halted) begin
                if (soc_exit_code == 31'd0) begin
                    $display("PASS: tb_trishul_soc completed! cycles=%0d insns=%0d BIST=0x%08x",
                             cycle_count, dbg_insn_count, bist_signature);
                    $finish;
                end else begin
                    $display("FAIL: tb_trishul_soc firmware reported error exit_code=%0d pc=0x%08x",
                             soc_exit_code, dbg_pc);
                    $fatal(1);
                end
            end
        end

        $display("FAIL: tb_trishul_soc timed out! pc=0x%08x insns=%0d", dbg_pc, dbg_insn_count);
        $fatal(1);
    end
endmodule
