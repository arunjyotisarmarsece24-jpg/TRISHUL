// ============================================================================
// TRISHUL Testbench — HFT Quant Dual-EMA Alpha & Pre-Trade Risk Firewall
// ============================================================================
`timescale 1ns/1ps

module tb_hft_engine;
    logic               clk;
    logic               rst_n;
    logic               tick_valid;
    logic               reset_ema;
    logic               auth_ok;
    logic               kill_switch;
    logic signed [31:0] price_q16;
    logic        [31:0] order_qty;
    logic signed [31:0] current_pos;
    logic        [31:0] max_order_qty;
    logic signed [31:0] max_position;
    logic signed [31:0] min_price_q16;
    logic signed [31:0] max_price_q16;
    logic signed [31:0] spread_thresh;
    logic               decision_valid;
    logic               order_approved;
    logic        [3:0]  reject_reason;
    logic signed [1:0]  trade_signal;
    logic signed [31:0] fast_ema_q16;
    logic signed [31:0] slow_ema_q16;
    logic        [31:0] tick_counter;

    hft_order_risk_engine dut (.*);

    initial clk = 1'b0;
    always #5 clk = ~clk;

    int errors = 0;

    task automatic send_tick(
        input logic signed [31:0] px_q16,
        input logic [31:0]        qty,
        input logic signed [31:0] pos,
        input bit                 auth,
        input bit                 kill,
        input bit                 rst_ema_in
    );
        @(negedge clk);
        price_q16   = px_q16;
        order_qty   = qty;
        current_pos = pos;
        auth_ok     = auth;
        kill_switch = kill;
        reset_ema   = rst_ema_in;
        tick_valid  = 1'b1;
        @(negedge clk);
        tick_valid  = 1'b0;
        reset_ema   = 1'b0;
        #1;
    endtask

    initial begin
        rst_n         = 1'b0;
        tick_valid    = 1'b0;
        reset_ema     = 1'b0;
        auth_ok       = 1'b1;
        kill_switch   = 1'b0;
        price_q16     = 32'sd0;
        order_qty     = 32'd0;
        current_pos   = 32'sd0;
        max_order_qty = 32'd50;
        max_position  = 32'sd100;
        min_price_q16 = 32'sd90 <<< 16;
        max_price_q16 = 32'sd150 <<< 16;
        spread_thresh = 32'sd1 <<< 15; // 0.5 in Q16.16

        repeat (2) @(posedge clk);
        rst_n = 1'b1;

        // Tick 1: Init EMA at 100.0 -> HOLD
        send_tick(32'sd100 <<< 16, 32'd10, 32'sd0, 1'b1, 1'b0, 1'b1);
        if (trade_signal !== 2'sd0 || order_approved !== 1'b0) begin
            $display("FAIL: Tick 1 should be HOLD"); errors++;
        end

        // Tick 2: Bullish jump to 108.0 -> BUY (+1), approved=1
        send_tick(32'sd108 <<< 16, 32'd10, 32'sd0, 1'b1, 1'b0, 1'b0);
        if (trade_signal !== 2'sd1 || order_approved !== 1'b1 || reject_reason !== 4'b0000) begin
            $display("FAIL: Tick 2 should approve BUY, sig=%0d app=%0d rsn=%b",
                     trade_signal, order_approved, reject_reason);
            errors++;
        end

        // Tick 3: Exceed max_order_qty (qty=75 > 50) -> reject_reason[1]=1
        send_tick(32'sd110 <<< 16, 32'd75, 32'sd0, 1'b1, 1'b0, 1'b0);
        if (order_approved !== 1'b0 || reject_reason[1] !== 1'b1) begin
            $display("FAIL: Tick 3 qty limit should reject, rsn=%b", reject_reason); errors++;
        end

        // Tick 4: Exceed position limit (pos=95 + 10 > 100) -> reject_reason[2]=1
        send_tick(32'sd112 <<< 16, 32'd10, 32'sd95, 1'b1, 1'b0, 1'b0);
        if (order_approved !== 1'b0 || reject_reason[2] !== 1'b1) begin
            $display("FAIL: Tick 4 position limit should reject, rsn=%b", reject_reason); errors++;
        end

        // Tick 5: Fat-finger price collar (px=200.0 > 150.0) -> reject_reason[3]=1
        send_tick(32'sd200 <<< 16, 32'd10, 32'sd0, 1'b1, 1'b0, 1'b0);
        if (order_approved !== 1'b0 || reject_reason[3] !== 1'b1) begin
            $display("FAIL: Tick 5 price collar should reject, rsn=%b", reject_reason); errors++;
        end

        // Tick 6: Failed auth (cybersecurity breach) -> reject_reason[0]=1
        send_tick(32'sd112 <<< 16, 32'd10, 32'sd0, 1'b0, 1'b0, 1'b0);
        if (order_approved !== 1'b0 || reject_reason[0] !== 1'b1) begin
            $display("FAIL: Tick 6 unauthenticated tick should reject, rsn=%b", reject_reason); errors++;
        end

        if (errors == 0) begin
            $display("PASS: tb_hft_engine all checks passed! ticks=%0d", tick_counter);
        end else begin
            $display("FAIL: tb_hft_engine failed with %0d errors", errors);
            $fatal(1);
        end
        $finish;
    end
endmodule
