// ============================================================================
// TRISHUL Day 003 — Self-Checking HFT Pre-Trade Risk Firewall Testbench
// Runs 8 directed audit scenarios (printing ALLOW/REJECT + bitmask [3:0])
// plus 1,000 pseudo-random order vectors and dumps tb_hft_risk_firewall.vcd.
// ============================================================================
`timescale 1ns/1ps

module tb_hft_risk_firewall;
    logic               clk;
    logic               rst_n;
    logic               valid_in;
    logic               auth_ok;
    logic               kill_switch;
    logic               is_buy;
    logic        [31:0] order_qty;
    logic        [31:0] order_price;
    logic signed [31:0] cur_pos;
    logic        [31:0] max_order_qty;
    logic signed [31:0] max_abs_pos;
    logic        [31:0] collar_low;
    logic        [31:0] collar_high;
    logic               allow;
    logic        [3:0]  reject_mask;
    logic signed [31:0] projected_pos;
    logic               valid_out;

    int errors = 0;
    int checks = 0;

    hft_risk_firewall dut (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(valid_in),
        .auth_ok(auth_ok),
        .kill_switch(kill_switch),
        .is_buy(is_buy),
        .order_qty(order_qty),
        .order_price(order_price),
        .cur_pos(cur_pos),
        .max_order_qty(max_order_qty),
        .max_abs_pos(max_abs_pos),
        .collar_low(collar_low),
        .collar_high(collar_high),
        .allow(allow),
        .reject_mask(reject_mask),
        .projected_pos(projected_pos),
        .valid_out(valid_out)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic apply_and_check(
        input string        label,
        input logic         t_auth,
        input logic         t_kill,
        input logic         t_buy,
        input logic  [31:0] t_qty,
        input logic  [31:0] t_price,
        input logic signed [31:0] t_pos,
        input logic  [31:0] t_max_qty,
        input logic signed [31:0] t_max_pos,
        input logic  [31:0] t_low,
        input logic  [31:0] t_high,
        input logic         verbose
    );
        logic signed [33:0] exp_next;
        logic signed [33:0] exp_max_pos;
        logic        [3:0]  exp_mask;
        logic               exp_allow;
        logic signed [31:0] exp_proj;

        exp_max_pos = $signed({{2{t_max_pos[31]}}, t_max_pos});
        exp_next = t_buy ? ($signed({{2{t_pos[31]}}, t_pos}) + $signed({2'b00, t_qty}))
                         : ($signed({{2{t_pos[31]}}, t_pos}) - $signed({2'b00, t_qty}));
        exp_mask[0] = (~t_auth) | t_kill;
        exp_mask[1] = (t_qty == 32'd0) | (t_qty > t_max_qty);
        exp_mask[2] = (t_max_pos < 32'sd0) | (exp_next > exp_max_pos)
                                           | (exp_next < -exp_max_pos);
        exp_mask[3] = (t_price < t_low) | (t_price > t_high);
        exp_allow = (exp_mask == 4'b0000);
        exp_proj  = exp_allow ? exp_next[31:0] : t_pos;

        @(negedge clk);
        valid_in      = 1'b1;
        auth_ok       = t_auth;
        kill_switch   = t_kill;
        is_buy        = t_buy;
        order_qty     = t_qty;
        order_price   = t_price;
        cur_pos       = t_pos;
        max_order_qty = t_max_qty;
        max_abs_pos   = t_max_pos;
        collar_low    = t_low;
        collar_high   = t_high;

        @(posedge clk);
        #1;
        checks++;
        if (valid_out !== 1'b1 || allow !== exp_allow || reject_mask !== exp_mask || projected_pos !== exp_proj) begin
            errors++;
            $display("FAIL [%s]: got allow=%b mask=%b proj=%0d | exp allow=%b mask=%b proj=%0d",
                     label, allow, reject_mask, projected_pos, exp_allow, exp_mask, exp_proj);
        end else if (verbose) begin
            $display("AUDIT [%-22s]: %s | mask=%b | proj_pos=%0d",
                     label, allow ? "ALLOW " : "REJECT", reject_mask, projected_pos);
        end
    endtask

    initial begin
        $dumpfile("tb_hft_risk_firewall.vcd");
        $dumpvars(0, tb_hft_risk_firewall);

        rst_n = 1'b0;
        valid_in = 1'b0;
        auth_ok = 1'b0;
        kill_switch = 1'b0;
        is_buy = 1'b1;
        order_qty = 32'd0;
        order_price = 32'd0;
        cur_pos = 32'sd0;
        max_order_qty = 32'd1000;
        max_abs_pos = 32'sd5000;
        collar_low = 32'd9900;
        collar_high = 32'd10100;

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1'b1;

        // 8 Directed Risk Firewall Scenarios
        apply_and_check("1_normal_buy",        1, 0, 1, 32'd250,  32'd10000,  32'sd1000, 32'd1000, 32'sd5000, 32'd9900, 32'd10100, 1);
        apply_and_check("2_kill_switch",       1, 1, 1, 32'd250,  32'd10000,  32'sd1000, 32'd1000, 32'sd5000, 32'd9900, 32'd10100, 1);
        apply_and_check("3_unauth_session",    0, 0, 0, 32'd250,  32'd10000,  32'sd1000, 32'd1000, 32'sd5000, 32'd9900, 32'd10100, 1);
        apply_and_check("4_fat_finger_qty",    1, 0, 1, 32'd2500, 32'd10000,  32'sd0,    32'd1000, 32'sd5000, 32'd9900, 32'd10100, 1);
        apply_and_check("5_zero_qty",          1, 0, 1, 32'd0,    32'd10000,  32'sd0,    32'd1000, 32'sd5000, 32'd9900, 32'd10100, 1);
        apply_and_check("6_long_pos_breach",   1, 0, 1, 32'd500,  32'd10000,  32'sd4700, 32'd1000, 32'sd5000, 32'd9900, 32'd10100, 1);
        apply_and_check("7_collar_high_breach",1, 0, 0, 32'd200,  32'd10500, -32'sd1000, 32'd1000, 32'sd5000, 32'd9900, 32'd10100, 1);
        apply_and_check("8_multi_gate_breach", 0, 1, 1, 32'd5000, 32'd9500,   32'sd4900, 32'd1000, 32'sd5000, 32'd9900, 32'd10100, 1);

        // 1,000 Randomized Stress Vectors
        for (int i = 0; i < 1000; i++) begin
            logic r_auth, r_kill, r_buy;
            logic [31:0] r_qty, r_px;
            logic signed [31:0] r_pos;
            r_auth = (($urandom() % 10) != 0);
            r_kill = (($urandom() % 12) == 0);
            r_buy  = ($urandom() % 2) != 0;
            r_qty  = $urandom() % 1500;
            r_px   = 32'd9800 + ($urandom() % 400);
            r_pos  = $signed(32'd4500) - $signed($urandom() % 9000);
            apply_and_check("rand", r_auth, r_kill, r_buy, r_qty, r_px, r_pos,
                            32'd1000, 32'sd5000, 32'd9900, 32'd10100, 0);
        end

        if (errors == 0) begin
            $display("PASS: tb_hft_risk_firewall all %0d checks (8 directed + 1000 random) passed!", checks);
        end else begin
            $fatal(1, "FAIL: tb_hft_risk_firewall recorded %0d errors out of %0d checks", errors, checks);
        end
        $finish;
    end

endmodule
