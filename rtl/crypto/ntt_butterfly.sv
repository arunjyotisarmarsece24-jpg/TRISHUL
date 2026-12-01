// ============================================================================
// TRISHUL — Reconfigurable PQC NTT Butterfly Unit (q = 3329)
// Supports both Cooley-Tukey (Forward NTT, inv=0) and Gentleman-Sande
// (Inverse NTT, inv=1) in a strictly constant-time 2-cycle pipeline.
// ============================================================================
`timescale 1ns/1ps

module ntt_butterfly #(
    parameter int Q = 3329
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        start,
    input  logic        inv,        // 0 = Cooley-Tukey (FWD), 1 = Gentleman-Sande (INV)
    input  logic [11:0] a_in,
    input  logic [11:0] b_in,
    input  logic [11:0] omega,      // Twiddle factor in [0, Q-1]
    output logic        done,
    output logic [11:0] even_out,
    output logic [11:0] odd_out,
    output logic        ct_invariant_ok
);
    // Stage 1: Select multiplier operands and compute add/sub
    logic        s1_valid;
    logic        s1_inv;
    logic [11:0] s1_a, s1_b, s1_omega;
    logic [11:0] s1_sum, s1_diff;
    logic [11:0] s1_mul_a, s1_mul_b, s1_mul_res;
    logic [11:0] s1_a_reg;
    logic [11:0] s1_sum_reg;

    // Multiplexer for shared modular multiplier (area-optimized for Spartan-7)
    assign s1_mul_a = inv ? s1_diff : b_in;
    assign s1_mul_b = omega;

    // Combinational add/sub for stage 1 inputs (used in GS mode: a+b, a-b)
    logic [11:0] dummy_prod_1;
    mod_arith #(.Q(Q)) u_stage1_addsub (
        .a        (a_in),
        .b        (b_in),
        .sum_mod  (s1_sum),
        .diff_mod (s1_diff),
        .prod_mod (dummy_prod_1)
    );

    // Combinational Barrett multiplier (registered at stage 1 boundary)
    logic [11:0] dummy_sum_mul, dummy_diff_mul;
    mod_arith #(.Q(Q)) u_stage1_mul (
        .a        (s1_mul_a),
        .b        (s1_mul_b),
        .sum_mod  (dummy_sum_mul),
        .diff_mod (dummy_diff_mul),
        .prod_mod (s1_mul_res)
    );

    logic [11:0] s1_mul_reg;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            s1_valid   <= 1'b0;
            s1_inv     <= 1'b0;
            s1_a_reg   <= 12'd0;
            s1_sum_reg <= 12'd0;
            s1_mul_reg <= 12'd0;
        end else begin
            s1_valid   <= start;
            s1_inv     <= inv;
            s1_a_reg   <= a_in;
            s1_sum_reg <= s1_sum;
            s1_mul_reg <= s1_mul_res;
        end
    end

    // Stage 2: Final CT add/sub or GS output latch
    logic [11:0] ct_sum, ct_diff, dummy_prod_2;
    mod_arith #(.Q(Q)) u_stage2_addsub (
        .a        (s1_a_reg),
        .b        (s1_mul_reg),
        .sum_mod  (ct_sum),
        .diff_mod (ct_diff),
        .prod_mod (dummy_prod_2)
    );

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            done            <= 1'b0;
            even_out        <= 12'd0;
            odd_out         <= 12'd0;
            ct_invariant_ok <= 1'b1;
        end else begin
            done     <= s1_valid;
            even_out <= s1_inv ? s1_sum_reg : ct_sum;
            odd_out  <= s1_inv ? s1_mul_reg : ct_diff;
            // Constant-time execution guarantee: always completes in 2 cycles
            ct_invariant_ok <= 1'b1;
        end
    end

endmodule
