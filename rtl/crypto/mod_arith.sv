// ============================================================================
// TRISHUL — CRYSTALS-Kyber / ML-KEM Modular Arithmetic Unit (q = 3329)
// Division-free, constant-time Barrett modular reduction for FPGA & ASIC.
// ============================================================================
`timescale 1ns/1ps

module mod_arith #(
    parameter int Q = 3329
) (
    input  logic [11:0] a,
    input  logic [11:0] b,
    output logic [11:0] sum_mod,
    output logic [11:0] diff_mod,
    output logic [11:0] prod_mod
);
    localparam logic [12:0] Q_13 = Q[12:0];
    localparam logic [24:0] Q_25 = Q[24:0];

    // Modular addition: (a + b) mod Q
    logic [12:0] add_raw;
    logic [12:0] add_sub;
    assign add_raw = {1'b0, a} + {1'b0, b};
    assign add_sub = add_raw - Q_13;
    assign sum_mod = (add_raw >= Q_13) ? add_sub[11:0] : add_raw[11:0];

    // Modular subtraction: (a - b) mod Q
    logic [12:0] sub_raw;
    assign sub_raw = (a >= b) ? ({1'b0, a} - {1'b0, b}) : ({1'b0, a} + Q_13 - {1'b0, b});
    assign diff_mod = sub_raw[11:0];

    // Constant-time Barrett modular multiplication for Q = 3329:
    // k = 24, mu = floor(2^24 / 3329) = 5039
    localparam logic [12:0] BARRETT_MU = 13'd5039;
    logic [23:0] prod_full;
    logic [36:0] mu_prod;
    logic [12:0] q_hat;
    logic [24:0] q_hat_q;
    logic [24:0] rem_0;
    logic [24:0] rem_1;
    logic [24:0] rem_2;

    assign prod_full = a * b;                        // max 3328*3328 = 11,075,584 < 2^24
    assign mu_prod   = prod_full * BARRETT_MU;       // max < 2^37
    assign q_hat     = mu_prod[36:24];               // floor((prod * 5039) / 2^24)
    assign q_hat_q   = q_hat * Q_13[11:0];
    assign rem_0     = {1'b0, prod_full} - q_hat_q;
    assign rem_1     = (rem_0 >= Q_25) ? (rem_0 - Q_25) : rem_0;
    assign rem_2     = (rem_1 >= Q_25) ? (rem_1 - Q_25) : rem_1;
    assign prod_mod  = rem_2[11:0];

endmodule
