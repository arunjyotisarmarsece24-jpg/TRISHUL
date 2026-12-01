// ============================================================================
// TRISHUL SoC Top — Unified RISC-V + PQC NTT + HFT Risk + BIST Architecture
// Memory Map:
//   0x0000_0000 .. 0x0000_0FFF : 4KB Unified BRAM (1024 x 32-bit words)
//   0x1000_0000 .. 0x1000_000C : System Cycle Counter + LFSR TRNG + MISR BIST
//   0x2000_0000 .. 0x2000_0010 : Cybersecurity PQC NTT Butterfly (q=3329)
//   0x3000_0000 .. 0x3000_002C : HFT Quant Dual-EMA + Pre-Trade Risk Firewall
//   0x4000_0000                : SoC Halt / Exit Status Mailbox
// ============================================================================
`timescale 1ns/1ps

module trishul_soc_top #(
    parameter string MEM_INIT_FILE = "sw/riscv_programs/trishul_firmware.hex"
) (
    input  logic        clk,
    input  logic        rst_n,
    output logic        soc_halted,
    output logic [30:0] soc_exit_code,
    output logic [31:0] cycle_count,
    output logic [31:0] bist_signature,
    output logic [31:0] dbg_pc,
    output logic [31:0] dbg_insn_count
);
    // Bus signals
    logic        mem_valid;
    logic        mem_we;
    logic [3:0]  mem_wstrb;
    logic [31:0] mem_addr;
    logic [31:0] mem_wdata;
    logic [31:0] mem_rdata;
    logic        mem_ready;

    // ------------------------------------------------------------------------
    // 1. RISC-V RV32I Processor Core
    // ------------------------------------------------------------------------
    trishul_rv32i_core u_cpu (
        .clk            (clk),
        .rst_n          (rst_n),
        .mem_valid      (mem_valid),
        .mem_we         (mem_we),
        .mem_wstrb      (mem_wstrb),
        .mem_addr       (mem_addr),
        .mem_wdata      (mem_wdata),
        .mem_rdata      (mem_rdata),
        .mem_ready      (mem_ready),
        .dbg_pc         (dbg_pc),
        .dbg_insn_count (dbg_insn_count)
    );

    // ------------------------------------------------------------------------
    // 2. 4KB Instruction / Data BRAM
    // ------------------------------------------------------------------------
    logic [31:0] bram [0:1023];
    initial begin
        integer idx;
        for (idx = 0; idx < 1024; idx = idx + 1) bram[idx] = 32'h0000_0013;
        if (MEM_INIT_FILE != "") begin
            $readmemh(MEM_INIT_FILE, bram);
        end
    end

    logic is_bram, is_sys, is_ntt, is_hft, is_halt;
    assign is_bram = (mem_addr[31:12] == 20'h00000);
    assign is_sys  = (mem_addr[31:8]  == 24'h100000);
    assign is_ntt  = (mem_addr[31:8]  == 24'h200000);
    assign is_hft  = (mem_addr[31:8]  == 24'h300000);
    assign is_halt = (mem_addr == 32'h4000_0000);

    // ------------------------------------------------------------------------
    // 3. System Cycle Counter + LFSR TRNG + MISR BIST
    // ------------------------------------------------------------------------
    logic        cnt_overflow;
    param_counter #(.WIDTH(32)) u_cycle_cnt (
        .clk      (clk),
        .rst_n    (rst_n),
        .en       (!soc_halted),
        .clear    (1'b0),
        .load     (1'b0),
        .load_val (32'd0),
        .count    (cycle_count),
        .overflow (cnt_overflow)
    );

    logic        lfsr_step, lfsr_reseed, bist_clear;
    logic [31:0] lfsr_seed_in, prng_word;
    logic [31:0] bist_obs_word;
    logic        ntt_done;
    logic        hft_decision_valid;

    lfsr_trng_bist u_bist (
        .clk            (clk),
        .rst_n          (rst_n),
        .step_lfsr      (lfsr_step),
        .reseed         (lfsr_reseed),
        .seed_in        (lfsr_seed_in),
        .bist_en        (ntt_done || hft_decision_valid),
        .bist_clear     (bist_clear),
        .dut_obs_word   (bist_obs_word),
        .prng_word      (prng_word),
        .bist_signature (bist_signature)
    );

    // ------------------------------------------------------------------------
    // 4. Cybersecurity PQC NTT Butterfly Accelerator (q = 3329)
    // ------------------------------------------------------------------------
    logic        ntt_start, ntt_inv, ntt_ct_ok;
    logic [11:0] ntt_a, ntt_b, ntt_omega, ntt_even, ntt_odd;
    logic        ntt_done_latch;
    logic [11:0] ntt_even_latch, ntt_odd_latch;

    ntt_butterfly #(.Q(3329)) u_ntt (
        .clk             (clk),
        .rst_n           (rst_n),
        .start           (ntt_start),
        .inv             (ntt_inv),
        .a_in            (ntt_a),
        .b_in            (ntt_b),
        .omega           (ntt_omega),
        .done            (ntt_done),
        .even_out        (ntt_even),
        .odd_out         (ntt_odd),
        .ct_invariant_ok (ntt_ct_ok)
    );

    // ------------------------------------------------------------------------
    // 5. HFT Quant Alpha & Pre-Trade Risk Engine
    // ------------------------------------------------------------------------
    logic               hft_tick_valid, hft_reset_ema, hft_auth_ok, hft_kill;
    logic signed [31:0] hft_price_q16, hft_cur_pos, hft_max_pos, hft_min_px, hft_max_px, hft_spread;
    logic        [31:0] hft_order_qty, hft_max_qty;
    logic               hft_order_approved;
    logic        [3:0]  hft_reject_reason;
    logic signed [1:0]  hft_trade_signal;
    logic signed [31:0] hft_fast_ema, hft_slow_ema;
    logic        [31:0] hft_tick_cnt;

    logic               hft_done_latch, hft_approved_latch;
    logic        [3:0]  hft_reason_latch;
    logic signed [1:0]  hft_signal_latch;

    hft_order_risk_engine u_hft (
        .clk            (clk),
        .rst_n          (rst_n),
        .tick_valid     (hft_tick_valid),
        .reset_ema      (hft_reset_ema),
        .auth_ok        (hft_auth_ok),
        .kill_switch    (hft_kill),
        .price_q16      (hft_price_q16),
        .order_qty      (hft_order_qty),
        .current_pos    (hft_cur_pos),
        .max_order_qty  (hft_max_qty),
        .max_position   (hft_max_pos),
        .min_price_q16  (hft_min_px),
        .max_price_q16  (hft_max_px),
        .spread_thresh  (hft_spread),
        .decision_valid (hft_decision_valid),
        .order_approved (hft_order_approved),
        .reject_reason  (hft_reject_reason),
        .trade_signal   (hft_trade_signal),
        .fast_ema_q16   (hft_fast_ema),
        .slow_ema_q16   (hft_slow_ema),
        .tick_counter   (hft_tick_cnt)
    );

    assign bist_obs_word = {4'b0, ntt_odd_latch, 4'b0, ntt_even_latch} ^
                           {24'b0, hft_signal_latch, hft_reason_latch, hft_approved_latch, hft_done_latch};

    // ------------------------------------------------------------------------
    // 6. Synchronous Single-Cycle BRAM + MMIO Controller
    // ------------------------------------------------------------------------
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            mem_ready          <= 1'b0;
            mem_rdata          <= 32'd0;
            soc_halted         <= 1'b0;
            soc_exit_code      <= 31'd0;
            lfsr_step          <= 1'b0;
            lfsr_reseed        <= 1'b0;
            lfsr_seed_in       <= 32'd0;
            bist_clear         <= 1'b0;
            ntt_start          <= 1'b0;
            ntt_inv            <= 1'b0;
            ntt_a              <= 12'd0;
            ntt_b              <= 12'd0;
            ntt_omega          <= 12'd0;
            ntt_done_latch     <= 1'b0;
            ntt_even_latch     <= 12'd0;
            ntt_odd_latch      <= 12'd0;
            hft_tick_valid     <= 1'b0;
            hft_reset_ema      <= 1'b0;
            hft_auth_ok        <= 1'b1;
            hft_kill           <= 1'b0;
            hft_price_q16      <= 32'sd0;
            hft_order_qty      <= 32'd0;
            hft_cur_pos        <= 32'sd0;
            hft_max_qty        <= 32'd100;
            hft_max_pos        <= 32'sd500;
            hft_min_px         <= 32'sd0;
            hft_max_px         <= 32'sh7FFF_FFFF;
            hft_spread         <= 32'sd0;
            hft_done_latch     <= 1'b0;
            hft_approved_latch <= 1'b0;
            hft_reason_latch   <= 4'd0;
            hft_signal_latch   <= 2'sd0;
        end else begin
            // One-cycle pulses default low
            mem_ready   <= 1'b0;
            lfsr_step   <= 1'b0;
            lfsr_reseed <= 1'b0;
            bist_clear  <= 1'b0;
            ntt_start   <= 1'b0;
            hft_tick_valid <= 1'b0;
            hft_reset_ema  <= 1'b0;

            if (ntt_done) begin
                ntt_done_latch <= 1'b1;
                ntt_even_latch <= ntt_even;
                ntt_odd_latch  <= ntt_odd;
            end
            if (hft_decision_valid) begin
                hft_done_latch     <= 1'b1;
                hft_approved_latch <= hft_order_approved;
                hft_reason_latch   <= hft_reject_reason;
                hft_signal_latch   <= hft_trade_signal;
            end

            if (mem_valid && !mem_ready) begin
                mem_ready <= 1'b1;

                if (is_bram) begin
                    if (mem_we) begin
                        bram[mem_addr[11:2]] <= mem_wdata;
                    end else begin
                        mem_rdata <= bram[mem_addr[11:2]];
                    end
                end else if (is_sys) begin
                    if (mem_we) begin
                        case (mem_addr[7:0])
                            8'h04: begin
                                if (mem_wdata == 32'd0) lfsr_step <= 1'b1;
                                else begin
                                    lfsr_reseed  <= 1'b1;
                                    lfsr_seed_in <= mem_wdata;
                                end
                            end
                            8'h08: bist_clear <= 1'b1;
                            default: ;
                        endcase
                    end else begin
                        case (mem_addr[7:0])
                            8'h00: mem_rdata <= cycle_count;
                            8'h04: mem_rdata <= prng_word;
                            8'h08: mem_rdata <= bist_signature;
                            default: mem_rdata <= 32'd0;
                        endcase
                    end
                end else if (is_ntt) begin
                    if (mem_we) begin
                        case (mem_addr[7:0])
                            8'h00: ntt_a     <= mem_wdata[11:0];
                            8'h04: ntt_b     <= mem_wdata[11:0];
                            8'h08: ntt_omega <= mem_wdata[11:0];
                            8'h0C: begin
                                ntt_inv <= mem_wdata[1];
                                if (mem_wdata[0]) begin
                                    ntt_start      <= 1'b1;
                                    ntt_done_latch <= 1'b0;
                                end
                            end
                            default: ;
                        endcase
                    end else begin
                        case (mem_addr[7:0])
                            8'h00: mem_rdata <= {20'd0, ntt_a};
                            8'h04: mem_rdata <= {20'd0, ntt_b};
                            8'h08: mem_rdata <= {20'd0, ntt_omega};
                            8'h0C: mem_rdata <= {30'd0, ntt_ct_ok, ntt_done_latch};
                            8'h10: mem_rdata <= {4'd0, ntt_odd_latch, 4'd0, ntt_even_latch};
                            default: mem_rdata <= 32'd0;
                        endcase
                    end
                end else if (is_hft) begin
                    if (mem_we) begin
                        case (mem_addr[7:0])
                            8'h00: hft_price_q16 <= $signed(mem_wdata);
                            8'h04: hft_order_qty <= mem_wdata;
                            8'h08: hft_cur_pos   <= $signed(mem_wdata);
                            8'h0C: hft_max_qty   <= mem_wdata;
                            8'h10: hft_max_pos   <= $signed(mem_wdata);
                            8'h14: hft_min_px    <= $signed(mem_wdata);
                            8'h18: hft_max_px    <= $signed(mem_wdata);
                            8'h1C: hft_spread    <= $signed(mem_wdata);
                            8'h20: begin
                                hft_tick_valid <= mem_wdata[0];
                                hft_reset_ema  <= mem_wdata[1];
                                hft_auth_ok    <= mem_wdata[2];
                                hft_kill       <= mem_wdata[3];
                                if (mem_wdata[0]) hft_done_latch <= 1'b0;
                            end
                            default: ;
                        endcase
                    end else begin
                        case (mem_addr[7:0])
                            8'h24: mem_rdata <= {24'd0, hft_signal_latch, hft_reason_latch, hft_approved_latch, hft_done_latch};
                            8'h28: mem_rdata <= $unsigned(hft_fast_ema);
                            8'h2C: mem_rdata <= $unsigned(hft_slow_ema);
                            default: mem_rdata <= 32'd0;
                        endcase
                    end
                end else if (is_halt && mem_we) begin
                    soc_halted    <= mem_wdata[31];
                    soc_exit_code <= mem_wdata[30:0];
                end else begin
                    mem_rdata <= 32'd0;
                end
            end
        end
    end

endmodule
