// ============================================================================
// TRISHUL Day 003 — Single-Cycle HFT Pre-Trade Risk Firewall
// Checks 4 independent risk gates in parallel in 1 deterministic clock cycle:
//   [0] Auth / Kill-Switch  (!auth_ok || kill_switch)
//   [1] Max Order Qty       (order_qty == 0 || order_qty > max_order_qty)
//   [2] Signed Position Cap (projected_pos > max_pos || projected_pos < -max_pos)
//   [3] Price Collar        (order_price < collar_low || order_price > collar_high)
// Uses 34-bit signed arithmetic for position projection to prevent overflow wrap.
// ============================================================================
`timescale 1ns/1ps

module hft_risk_firewall (
    input  logic               clk,
    input  logic               rst_n,
    input  logic               valid_in,
    input  logic               auth_ok,
    input  logic               kill_switch,
    input  logic               is_buy,         // 1: BUY (+qty), 0: SELL (-qty)
    input  logic        [31:0] order_qty,      // Unsigned order size
    input  logic        [31:0] order_price,    // Order limit price (ticks / Q16.16)
    input  logic signed [31:0] cur_pos,        // Current signed inventory
    input  logic        [31:0] max_order_qty,  // Max single-order quantity
    input  logic signed [31:0] max_abs_pos,    // Symmetric inventory limit (>= 0)
    input  logic        [31:0] collar_low,     // Min allowed price
    input  logic        [31:0] collar_high,    // Max allowed price
    output logic               allow,          // 1 iff valid_in && reject_mask == 4'b0
    output logic        [3:0]  reject_mask,    // Bitmask of violated gates
    output logic signed [31:0] projected_pos,  // Resulting position if allowed
    output logic               valid_out
);

    logic signed [33:0] cur_pos_ext;
    logic signed [33:0] qty_ext;
    logic signed [33:0] max_pos_ext;
    logic signed [33:0] next_pos_ext;
    logic        [3:0]  comb_mask;

    assign cur_pos_ext = $signed({{2{cur_pos[31]}}, cur_pos});
    assign qty_ext     = $signed({2'b00, order_qty});
    assign max_pos_ext = $signed({{2{max_abs_pos[31]}}, max_abs_pos});

    always_comb begin
        if (is_buy) begin
            next_pos_ext = cur_pos_ext + qty_ext;
        end else begin
            next_pos_ext = cur_pos_ext - qty_ext;
        end

        comb_mask[0] = (~auth_ok) | kill_switch;
        comb_mask[1] = (order_qty == 32'd0) | (order_qty > max_order_qty);
        comb_mask[2] = (max_abs_pos < 32'sd0) | (next_pos_ext > max_pos_ext) | (next_pos_ext < -max_pos_ext);
        comb_mask[3] = (order_price < collar_low) | (order_price > collar_high);
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            allow         <= 1'b0;
            reject_mask   <= 4'b0000;
            projected_pos <= 32'sd0;
            valid_out     <= 1'b0;
        end else if (valid_in) begin
            valid_out     <= 1'b1;
            reject_mask   <= comb_mask;
            allow         <= (comb_mask == 4'b0000);
            projected_pos <= (comb_mask == 4'b0000) ? next_pos_ext[31:0] : cur_pos;
        end else begin
            valid_out     <= 1'b0;
            allow         <= 1'b0;
        end
    end

endmodule
