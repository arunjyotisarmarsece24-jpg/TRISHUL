// ============================================================================
// TRISHUL Day 002 — Self-Checking Q16.16 Saturation ALU Testbench
// Exercises directed edge traps (INT32_MIN ABS, RNE ties, +/- saturation)
// plus 1,000+ pseudo-random bit-vectors and dumps `tb_q16_16_alu.vcd`.
// ============================================================================
`timescale 1ns/1ps

module tb_q16_16_alu;
    localparam logic [2:0] OP_ADD = 3'd0;
    localparam logic [2:0] OP_SUB = 3'd1;
    localparam logic [2:0] OP_MUL = 3'd2;
    localparam logic [2:0] OP_MAC = 3'd3;
    localparam logic [2:0] OP_ABS = 3'd4;

    localparam logic signed [31:0] Q_MAX = 32'sh7FFF_FFFF;
    localparam logic signed [31:0] Q_MIN = 32'sh8000_0000;
    localparam logic signed [63:0] Q_MAX_64 = 64'sh0000_0000_7FFF_FFFF;
    localparam logic signed [63:0] Q_MIN_64 = 64'shFFFF_FFFF_8000_0000;

    logic               clk;
    logic               rst_n;
    logic               valid_in;
    logic        [2:0]  op;
    logic signed [31:0] a;
    logic signed [31:0] b;
    logic signed [31:0] acc;
    logic signed [31:0] result;
    logic               sat_pos;
    logic               sat_neg;
    logic               zero;
    logic               valid_out;

    int errors = 0;
    int checks = 0;

    q16_16_alu dut (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(valid_in),
        .op(op),
        .a(a),
        .b(b),
        .acc(acc),
        .result(result),
        .sat_pos(sat_pos),
        .sat_neg(sat_neg),
        .zero(zero),
        .valid_out(valid_out)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic apply_and_check(
        input logic        [2:0]  t_op,
        input logic signed [31:0] t_a,
        input logic signed [31:0] t_b,
        input logic signed [31:0] t_acc,
        input logic signed [31:0] exp_res,
        input logic               exp_sp,
        input logic               exp_sn,
        input string              label,
        input bit                 verbose
    );
        begin
            @(negedge clk);
            valid_in = 1'b1;
            op       = t_op;
            a        = t_a;
            b        = t_b;
            acc      = t_acc;
            @(posedge clk); #1;
            checks++;
            if (verbose) begin
                $display("%6t ns | op=%0d | a=%08x b=%08x | res=%08x sp=%b sn=%b z=%b | %s",
                         $time, t_op, t_a, t_b, result, sat_pos, sat_neg, zero, label);
            end
            if (valid_out !== 1'b1 || result !== exp_res ||
                sat_pos !== exp_sp || sat_neg !== exp_sn ||
                zero !== (exp_res == 32'sd0)) begin
                $display("FAIL: %s | got res=%08x sp=%b sn=%b | exp res=%08x sp=%b sn=%b",
                         label, result, sat_pos, sat_neg, exp_res, exp_sp, exp_sn);
                errors++;
            end
        end
    endtask

    // Reference golden predictor for randomized tests
    task automatic check_random_vec(
        input logic        [2:0]  t_op,
        input logic signed [31:0] t_a,
        input logic signed [31:0] t_b,
        input logic signed [31:0] t_acc
    );
        logic signed [63:0] p64;
        logic               rup;
        logic signed [63:0] pq;
        logic signed [63:0] wr;
        logic signed [31:0] er;
        logic               esp;
        logic               esn;
        begin
            p64 = $signed(t_a) * $signed(t_b);
            rup = p64[15] && ((|p64[14:0]) || p64[16]);
            pq  = (p64 >>> 16) + (rup ? 64'sd1 : 64'sd0);
            case (t_op)
                OP_ADD:  wr = {{32{t_a[31]}}, t_a} + {{32{t_b[31]}}, t_b};
                OP_SUB:  wr = {{32{t_a[31]}}, t_a} - {{32{t_b[31]}}, t_b};
                OP_MUL:  wr = pq;
                OP_MAC:  wr = {{32{t_acc[31]}}, t_acc} + pq;
                OP_ABS:  wr = (t_a < 32'sd0) ? -{{32{t_a[31]}}, t_a} : {{32{t_a[31]}}, t_a};
                default: wr = 64'sd0;
            endcase
            if (wr > Q_MAX_64) begin
                er = Q_MAX; esp = 1'b1; esn = 1'b0;
            end else if (wr < Q_MIN_64) begin
                er = Q_MIN; esp = 1'b0; esn = 1'b1;
            end else begin
                er = wr[31:0]; esp = 1'b0; esn = 1'b0;
            end
            apply_and_check(t_op, t_a, t_b, t_acc, er, esp, esn, "PRNG", 1'b0);
        end
    endtask

    logic [31:0] rng;
    function automatic logic [31:0] next_rng(input logic [31:0] s);
        logic [31:0] x;
        begin
            x = s;
            x = x ^ (x << 13);
            x = x ^ (x >> 17);
            x = x ^ (x << 5);
            return x;
        end
    endfunction

    initial begin
        $dumpfile("tb_q16_16_alu.vcd");
        $dumpvars(0, tb_q16_16_alu);

        $display("-------------------------------------------------------------------------------------");
        $display("  Time    | op | a        b        | result   sp sn z | Directed Torture Case");
        $display("-------------------------------------------------------------------------------------");

        rst_n = 1'b0; valid_in = 1'b0; op = 3'd0; a = 32'sd0; b = 32'sd0; acc = 32'sd0;
        @(posedge clk); #1;
        if (result !== 32'sd0 || valid_out !== 1'b0 || zero !== 1'b1) begin
            $display("FAIL: Reset state invalid");
            errors++;
        end
        rst_n = 1'b1;

        // 1. Exact fixed-point arithmetic: 1.5 + (-0.25) = 1.25 (0x0001_4000)
        apply_and_check(OP_ADD, 32'sh0001_8000, -32'sh0000_4000, 32'sd0, 32'sh0001_4000, 1'b0, 1'b0, "1.5 + (-0.25) = 1.25", 1'b1);
        // 2. Positive overflow saturation: Q_MAX + 1.0 -> Q_MAX, sat_pos=1
        apply_and_check(OP_ADD, Q_MAX, 32'sh0001_0000, 32'sd0, Q_MAX, 1'b1, 1'b0, "ADD positive saturation", 1'b1);
        // 3. Negative underflow saturation: Q_MIN - 1.0 -> Q_MIN, sat_neg=1
        apply_and_check(OP_SUB, Q_MIN, 32'sh0001_0000, 32'sd0, Q_MIN, 1'b0, 1'b1, "SUB negative saturation", 1'b1);
        // 4. Signed multiplication: (-1.5) * (-2.25) = +3.375 (0x0003_6000)
        apply_and_check(OP_MUL, -32'sh0001_8000, -32'sh0002_4000, 32'sd0, 32'sh0003_6000, 1'b0, 1'b0, "(-1.5)*(-2.25)=+3.375", 1'b1);
        // 5. Convergent Round-to-Nearest-Even (RNE) exact 0.5 LSB ties:
        //    (1 LSB = 2^-16 = 1). 1 * (0.5) -> prod = 0x8000 (even LSB=0 -> round to 0)
        apply_and_check(OP_MUL, 32'sh0000_0001, 32'sh0000_8000, 32'sd0, 32'sh0000_0000, 1'b0, 1'b0, "RNE tie-to-even (LSB=0 -> 0)", 1'b1);
        //    (3 LSBs) * (0.5) -> prod = 0x1_8000 (odd LSB=1 -> round to 2)
        apply_and_check(OP_MUL, 32'sh0000_0003, 32'sh0000_8000, 32'sd0, 32'sh0000_0002, 1'b0, 1'b0, "RNE tie-to-even (LSB=1 -> 2)", 1'b1);
        // 6. Multiplication saturation: 30000.0 * 2.0 -> Q_MAX
        apply_and_check(OP_MUL, 32'sh7530_0000, 32'sh0002_0000, 32'sd0, Q_MAX, 1'b1, 1'b0, "MUL positive saturation", 1'b1);
        // 7. Multiplication negative saturation: -30000.0 * 2.0 -> Q_MIN
        apply_and_check(OP_MUL, -32'sh7530_0000, 32'sh0002_0000, 32'sd0, Q_MIN, 1'b0, 1'b1, "MUL negative saturation", 1'b1);
        // 8. MAC: 10.0 + (-2.5 * 3.0) = 2.5 (0x0002_8000)
        apply_and_check(OP_MAC, -32'sh0002_8000, 32'sh0003_0000, 32'sh000A_0000, 32'sh0002_8000, 1'b0, 1'b0, "MAC 10 + (-2.5*3) = 2.5", 1'b1);
        // 9. ABS(INT32_MIN) two's-complement saturation trap! Must clamp to Q_MAX, NOT wrap to Q_MIN!
        apply_and_check(OP_ABS, Q_MIN, 32'sd0, 32'sd0, Q_MAX, 1'b1, 1'b0, "ABS(INT32_MIN) -> Q_MAX clamp", 1'b1);
        // 10. Zero result check
        apply_and_check(OP_ADD, 32'sh0005_4321, -32'sh0005_4321, 32'sd0, 32'sd0, 1'b0, 1'b0, "Zero cancellation flag", 1'b1);

        // 11. 1,000 randomized stress vectors across all 5 operations
        rng = 32'hCAFE_BABE;
        for (int i = 0; i < 1000; i++) begin
            logic [2:0] rop;
            logic signed [31:0] ra, rb, racc;
            rng  = next_rng(rng); rop  = rng[2:0] % 5;
            rng  = next_rng(rng); ra   = $signed(rng);
            rng  = next_rng(rng); rb   = $signed(rng);
            rng  = next_rng(rng); racc = $signed(rng);
            check_random_vec(rop, ra, rb, racc);
        end

        @(negedge clk);
        valid_in = 1'b0;
        @(posedge clk); #1;
        if (valid_out !== 1'b0) begin
            $display("FAIL: valid_out did not deassert when valid_in=0");
            errors++;
        end

        $display("-------------------------------------------------------------------------------------");
        if (errors == 0) begin
            $display("PASS: tb_q16_16_alu all %0d checks (11 directed + 1000 random) passed!", checks);
        end else begin
            $display("FAIL: tb_q16_16_alu failed with %0d errors across %0d checks", errors, checks);
            $fatal(1, "Simulation failed");
        end
        $finish;
    end
endmodule
