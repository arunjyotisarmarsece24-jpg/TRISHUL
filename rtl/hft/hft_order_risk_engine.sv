// ============================================================================
// TRISHUL — Ultra-Low-Latency HFT Quant Alpha & Pre-Trade Risk Firewall
// Single-cycle deterministic Q16.16 fixed-point dual-EMA crossover +
// hardware risk gate (max order qty, position limit, price collar, auth/kill).
// ============================================================================
`timescale 1ns/1ps

module hft_order_risk_engine (
    input  logic               clk,
    input  logic               rst_n,
    input  logic               tick_valid,
    input  logic               reset_ema,
    input  logic               auth_ok,         // Authenticated session / PQC HMAC passed
    input  logic               kill_switch,     // Emergency halt
    input  logic signed [31:0] price_q16,       // Market price in Q16.16 fixed-point
    input  logic        [31:0] order_qty,       // Proposed order size
    input  logic signed [31:0] current_pos,     // Current signed inventory
    input  logic        [31:0] max_order_qty,   // Risk limit: max qty per order
    input  logic signed [31:0] max_position,    // Risk limit: max |position|
    input  logic signed [31:0] min_price_q16,   // Price collar floor
    input  logic signed [31:0] max_price_q16,   // Price collar ceiling
    input  logic signed [31:0] spread_thresh,   // Minimum |fast - slow| for signal
    output logic               decision_valid,
    output logic               order_approved,
    output logic        [3:0]  reject_reason,   // bit0=auth/kill, bit1=qty, bit2=pos, bit3=collar
    output logic signed [1:0]  trade_signal,    // +1 BUY, -1 SELL, 0 HOLD
    output logic signed [31:0] fast_ema_q16,
    output logic signed [31:0] slow_ema_q16,
    output logic        [31:0] tick_counter
);
    logic ema_initialized;

    // Sign/zero-extended 33-bit values for overflow-safe position checks
    logic signed [32:0] current_pos_ext;
    logic signed [32:0] max_pos_ext;
    logic signed [32:0] order_qty_ext;
    assign current_pos_ext = {{1{current_pos[31]}}, current_pos};
    assign max_pos_ext     = {{1{max_position[31]}}, max_position};
    assign order_qty_ext   = $signed({1'b0, order_qty});

    // Next EMA values: alpha_fast = 1/4 (>>> 2), alpha_slow = 1/16 (>>> 4)
    logic signed [31:0] next_fast_ema;
    logic signed [31:0] next_slow_ema;

    always_comb begin
        if (!ema_initialized || reset_ema) begin
            next_fast_ema = price_q16;
            next_slow_ema = price_q16;
        end else begin
            next_fast_ema = fast_ema_q16 + ((price_q16 - fast_ema_q16) >>> 2);
            next_slow_ema = slow_ema_q16 + ((price_q16 - slow_ema_q16) >>> 4);
        end
    end

    // Quant alpha signal (dual EMA crossover with hysteresis threshold)
    logic signed [1:0] next_signal;
    always_comb begin
        if (next_fast_ema > (next_slow_ema + spread_thresh)) begin
            next_signal = 2'sd1;   // BUY
        end else if ((next_fast_ema + spread_thresh) < next_slow_ema) begin
            next_signal = -2'sd1;  // SELL
        end else begin
            next_signal = 2'sd0;   // HOLD
        end
    end

    // Pre-trade risk & cybersecurity checks
    logic               fail_auth_kill;
    logic               fail_qty;
    logic               fail_pos;
    logic               fail_collar;
    logic signed [32:0] proposed_pos;

    always_comb begin
        fail_auth_kill = (!auth_ok) || kill_switch;
        fail_qty       = (order_qty == 32'd0) || (order_qty > max_order_qty);
        fail_collar    = (price_q16 < min_price_q16) || (price_q16 > max_price_q16);

        if (next_signal == 2'sd1) begin
            proposed_pos = current_pos_ext + order_qty_ext;
        end else if (next_signal == -2'sd1) begin
            proposed_pos = current_pos_ext - order_qty_ext;
        end else begin
            proposed_pos = current_pos_ext;
        end

        fail_pos = (proposed_pos > max_pos_ext) || (proposed_pos < -max_pos_ext);
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            ema_initialized <= 1'b0;
            fast_ema_q16    <= 32'sd0;
            slow_ema_q16    <= 32'sd0;
            decision_valid  <= 1'b0;
            order_approved  <= 1'b0;
            reject_reason   <= 4'b0000;
            trade_signal    <= 2'sd0;
            tick_counter    <= 32'd0;
        end else begin
            decision_valid <= tick_valid;
            if (reset_ema) begin
                ema_initialized <= 1'b0;
            end
            if (tick_valid) begin
                ema_initialized <= 1'b1;
                fast_ema_q16    <= next_fast_ema;
                slow_ema_q16    <= next_slow_ema;
                trade_signal    <= next_signal;
                reject_reason   <= {fail_collar, fail_pos, fail_qty, fail_auth_kill};
                order_approved  <= (next_signal != 2'sd0) &&
                                   !(fail_auth_kill || fail_qty || fail_pos || fail_collar);
                tick_counter    <= tick_counter + 32'd1;
            end
        end
    end

endmodule
