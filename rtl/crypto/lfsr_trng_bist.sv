// ============================================================================
// TRISHUL — Hardware Entropy Whitening (Galois LFSR) + MISR BIST Engine
// Used for cryptographic nonce/mask generation and Built-In Self-Test (BIST)
// signature compression across PQC and HFT hardware pipelines.
// ============================================================================
`timescale 1ns/1ps

module lfsr_trng_bist (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        step_lfsr,
    input  logic        reseed,
    input  logic [31:0] seed_in,
    input  logic        bist_en,
    input  logic        bist_clear,
    input  logic [31:0] dut_obs_word,
    output logic [31:0] prng_word,
    output logic [31:0] bist_signature
);
    // 32-bit maximal-period Galois LFSR polynomial: x^32 + x^22 + x^2 + x + 1
    localparam logic [31:0] LFSR_MASK = 32'h8020_0003;
    localparam logic [31:0] DEFAULT_SEED = 32'hA5A5_5A3C;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            prng_word <= DEFAULT_SEED;
        end else if (reseed) begin
            prng_word <= (seed_in == 32'd0) ? DEFAULT_SEED : seed_in;
        end else if (step_lfsr) begin
            if (prng_word[0]) begin
                prng_word <= (prng_word >> 1) ^ LFSR_MASK;
            end else begin
                prng_word <= (prng_word >> 1);
            end
        end
    end

    // 32-bit MISR signature compressor for deterministic BIST verification
    always_ff @(posedge clk) begin
        if (!rst_n || bist_clear) begin
            bist_signature <= 32'h0000_0001;
        end else if (bist_en) begin
            if (bist_signature[0]) begin
                bist_signature <= ((bist_signature >> 1) ^ LFSR_MASK) ^ dut_obs_word;
            end else begin
                bist_signature <= (bist_signature >> 1) ^ dut_obs_word;
            end
        end
    end

endmodule
