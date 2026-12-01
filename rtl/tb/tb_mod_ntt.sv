// ============================================================================
// TRISHUL Testbench — PQC Modular Arithmetic, NTT Butterfly & LFSR/BIST
// ============================================================================
`timescale 1ns/1ps

module tb_mod_ntt;
    localparam int Q = 3329;

    logic        clk;
    logic        rst_n;
    logic        start;
    logic        inv;
    logic [11:0] a_in, b_in, omega;
    logic        done, ct_invariant_ok;
    logic [11:0] even_out, odd_out;

    // Combinational modular arithmetic DUT
    logic [11:0] sum_mod, diff_mod, prod_mod;
    mod_arith #(.Q(Q)) u_mod (
        .a        (a_in),
        .b        (b_in),
        .sum_mod  (sum_mod),
        .diff_mod (diff_mod),
        .prod_mod (prod_mod)
    );

    // NTT Butterfly DUT
    ntt_butterfly #(.Q(Q)) u_ntt (
        .clk             (clk),
        .rst_n           (rst_n),
        .start           (start),
        .inv             (inv),
        .a_in            (a_in),
        .b_in            (b_in),
        .omega           (omega),
        .done            (done),
        .even_out        (even_out),
        .odd_out         (odd_out),
        .ct_invariant_ok (ct_invariant_ok)
    );

    // LFSR + BIST DUT
    logic        step_lfsr, reseed, bist_en, bist_clear;
    logic [31:0] seed_in, dut_obs_word, prng_word, bist_signature;
    assign dut_obs_word = {4'd0, odd_out, 4'd0, even_out};

    lfsr_trng_bist u_bist (
        .clk            (clk),
        .rst_n          (rst_n),
        .step_lfsr      (step_lfsr),
        .reseed         (reseed),
        .seed_in        (seed_in),
        .bist_en        (done),
        .bist_clear     (bist_clear),
        .dut_obs_word   (dut_obs_word),
        .prng_word      (prng_word),
        .bist_signature (bist_signature)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    int errors = 0;

    task automatic verify_mod(input int x, input int y);
        int exp_sum, exp_diff, exp_prod;
        a_in = x[11:0];
        b_in = y[11:0];
        #1;
        exp_sum  = (x + y) % Q;
        exp_diff = (x - y + Q) % Q;
        exp_prod = (x * y) % Q;
        if (sum_mod !== exp_sum[11:0] || diff_mod !== exp_diff[11:0] || prod_mod !== exp_prod[11:0]) begin
            $display("FAIL mod_arith(%0d,%0d): got (%0d,%0d,%0d) exp (%0d,%0d,%0d)",
                     x, y, sum_mod, diff_mod, prod_mod, exp_sum, exp_diff, exp_prod);
            errors++;
        end
    endtask

    task automatic verify_ntt(input bit inv_mode, input int a_v, input int b_v, input int w_v);
        int t_val, exp_e, exp_o;
        @(negedge clk);
        inv   = inv_mode;
        a_in  = a_v[11:0];
        b_in  = b_v[11:0];
        omega = w_v[11:0];
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        @(posedge clk);
        #1;
        if (done !== 1'b1 || ct_invariant_ok !== 1'b1) begin
            $display("FAIL NTT constant-time done check!");
            errors++;
        end
        if (!inv_mode) begin
            t_val = (b_v * w_v) % Q;
            exp_e = (a_v + t_val) % Q;
            exp_o = (a_v - t_val + Q) % Q;
        end else begin
            exp_e = (a_v + b_v) % Q;
            exp_o = (((a_v - b_v + Q) % Q) * w_v) % Q;
        end
        if (even_out !== exp_e[11:0] || odd_out !== exp_o[11:0]) begin
            $display("FAIL NTT(inv=%0d, a=%0d, b=%0d, w=%0d): got (%0d,%0d) exp (%0d,%0d)",
                     inv_mode, a_v, b_v, w_v, even_out, odd_out, exp_e, exp_o);
            errors++;
        end
    endtask

    initial begin
        rst_n      = 1'b0;
        start      = 1'b0;
        inv        = 1'b0;
        a_in       = 12'd0;
        b_in       = 12'd0;
        omega      = 12'd0;
        step_lfsr  = 1'b0;
        reseed     = 1'b0;
        seed_in    = 32'd0;
        bist_clear = 1'b0;

        repeat (2) @(posedge clk);
        rst_n = 1'b1;

        // Boundary and randomized Barrett modular arithmetic tests
        verify_mod(0, 0);
        verify_mod(3328, 3328);
        verify_mod(1, 3328);
        verify_mod(1234, 2345);
        verify_mod(3327, 2999);
        for (int i = 0; i < 100; i++) begin
            verify_mod((i * 137 + 19) % Q, (i * 977 + 53) % Q);
        end

        // Forward CT & Inverse GS NTT butterfly tests
        verify_ntt(1'b0, 1234, 2345, 17);
        verify_ntt(1'b0, 3328, 3328, 3328);
        verify_ntt(1'b1, 1000, 500, 1729);
        verify_ntt(1'b1, 1151, 1317, 2741);

        // LFSR stepping & non-zero signature check
        step_lfsr = 1'b1;
        repeat (10) @(posedge clk);
        step_lfsr = 1'b0;
        if (prng_word == 32'd0 || bist_signature == 32'd0) begin
            $display("FAIL LFSR/BIST zero state!");
            errors++;
        end

        if (errors == 0) begin
            $display("PASS: tb_mod_ntt all checks passed! BIST_SIG=0x%08x", bist_signature);
        end else begin
            $display("FAIL: tb_mod_ntt failed with %0d errors", errors);
            $fatal(1);
        end
        $finish;
    end
endmodule
