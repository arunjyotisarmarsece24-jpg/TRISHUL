// ============================================================================
// TRISHUL Day 002 — Constant-Time Signed Q16.16 Fixed-Point Saturation ALU
// Billion-Dollar Applications:
//   1. HFT Quant: Multiplier-free/fixed-point order-book alpha & risk math
//      with deterministic 1-cycle latency and zero FPU area/denormal traps.
//   2. Hardware Security & Safety: Symmetric saturation prevents silent 2's
//      complement wraparound (e.g., +32767 -> -32768 price/position flip) and
//      convergent Round-to-Nearest-Even (RNE) eliminates systematic DC bias.
// ============================================================================
`timescale 1ns/1ps

module q16_16_alu (
    input  logic               clk,
    input  logic               rst_n,      // Active-low synchronous reset
    input  logic               valid_in,   // Input strobe
    input  logic        [2:0]  op,         // 0:ADD, 1:SUB, 2:MUL, 3:MAC, 4:ABS
    input  logic signed [31:0] a,          // Q16.16 signed operand A
    input  logic signed [31:0] b,          // Q16.16 signed operand B
    input  logic signed [31:0] acc,        // Q16.16 signed accumulator (for MAC)
    output logic signed [31:0] result,     // Q16.16 saturated result
    output logic               sat_pos,    // Clamped to +32767.99998474 (0x7FFFFFFF)
    output logic               sat_neg,    // Clamped to -32768.0         (0x80000000)
    output logic               zero,       // Result == 0
    output logic               valid_out   // 1-cycle registered valid
);

    localparam logic [2:0] OP_ADD = 3'd0;
    localparam logic [2:0] OP_SUB = 3'd1;
    localparam logic [2:0] OP_MUL = 3'd2;
    localparam logic [2:0] OP_MAC = 3'd3;
    localparam logic [2:0] OP_ABS = 3'd4;

    localparam logic signed [31:0] Q_MAX = 32'sh7FFF_FFFF;
    localparam logic signed [31:0] Q_MIN = 32'sh8000_0000;
    localparam logic signed [63:0] Q_MAX_64 = 64'sh0000_0000_7FFF_FFFF;
    localparam logic signed [63:0] Q_MIN_64 = 64'shFFFF_FFFF_8000_0000;

    // Full-precision combinational datapath (evaluated in constant 1 cycle)
    logic signed [63:0] prod_64;
    logic               guard_bit;
    logic               round_bit;
    logic               sticky_bit;
    logic               lsb_bit;
    logic signed [63:0] prod_q16;
    logic signed [63:0] a_ext;
    logic signed [63:0] b_ext;
    logic signed [63:0] acc_ext;
    logic signed [63:0] wide_res;
    logic signed [31:0] wide_lo;
    logic signed [31:0] next_res;
    logic               next_sat_pos;
    logic               next_sat_neg;

    // Continuous assigns avoid Icarus Verilog `always_* constant select` warning
    assign prod_64    = $signed(a) * $signed(b);
    assign lsb_bit    = prod_64[16];
    assign guard_bit  = prod_64[15];
    assign sticky_bit = |prod_64[14:0];
    assign round_bit  = guard_bit && (sticky_bit || lsb_bit);
    assign prod_q16   = (prod_64 >>> 16) + (round_bit ? 64'sd1 : 64'sd0);
    assign a_ext      = {{32{a[31]}}, a};
    assign b_ext      = {{32{b[31]}}, b};
    assign acc_ext    = {{32{acc[31]}}, acc};
    assign wide_lo    = wide_res[31:0];

    always @(*) begin
        // Select operation in wide 64-bit space to preclude intermediate overflow
        case (op)
            OP_ADD:  wide_res = a_ext + b_ext;
            OP_SUB:  wide_res = a_ext - b_ext;
            OP_MUL:  wide_res = prod_q16;
            OP_MAC:  wide_res = acc_ext + prod_q16;
            OP_ABS:  wide_res = (a < 32'sd0) ? -a_ext : a_ext;
            default: wide_res = 64'sd0;
        endcase

        // Symmetric saturation clamp to [Q_MIN, Q_MAX]
        if (wide_res > Q_MAX_64) begin
            next_res     = Q_MAX;
            next_sat_pos = 1'b1;
            next_sat_neg = 1'b0;
        end else if (wide_res < Q_MIN_64) begin
            next_res     = Q_MIN;
            next_sat_pos = 1'b0;
            next_sat_neg = 1'b1;
        end else begin
            next_res     = wide_lo;
            next_sat_pos = 1'b0;
            next_sat_neg = 1'b0;
        end
    end

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            result    <= 32'sd0;
            sat_pos   <= 1'b0;
            sat_neg   <= 1'b0;
            zero      <= 1'b1;
            valid_out <= 1'b0;
        end else begin
            valid_out <= valid_in;
            if (valid_in) begin
                result  <= next_res;
                sat_pos <= next_sat_pos;
                sat_neg <= next_sat_neg;
                zero    <= (next_res == 32'sd0);
            end
        end
    end

endmodule
