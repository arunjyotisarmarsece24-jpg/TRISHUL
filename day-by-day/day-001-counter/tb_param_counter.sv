// ============================================================================
// TRISHUL Day 001 — Parameterized Synchronous Counter (Self-Checking TB)
// Prints a cycle-by-cycle trace table and generates `tb_param_counter.vcd`
// so you can inspect every transition both in terminal and in GTKWave.
// ============================================================================
`timescale 1ns/1ps

module tb_param_counter;
    localparam int WIDTH = 8;

    logic             clk;
    logic             rst_n;
    logic             en;
    logic             clear;
    logic             load;
    logic [WIDTH-1:0] load_val;
    logic [WIDTH-1:0] count;
    logic             overflow;

    int errors = 0;

    param_counter #(.WIDTH(WIDTH)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .en(en),
        .clear(clear),
        .load(load),
        .load_val(load_val),
        .count(count),
        .overflow(overflow)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task automatic log_state(input string label);
        $display("%6t ns |   %b   |  %b |   %b  |   %b   |   %3d |    %b     | %s",
                 $time, rst_n, en, load, clear, count, overflow, label);
    endtask

    task automatic check_eq(input logic [WIDTH-1:0] got, input logic [WIDTH-1:0] exp, input string msg);
        log_state(msg);
        if (got !== exp) begin
            $display("FAIL: %s | got=%0d exp=%0d", msg, got, exp);
            errors++;
        end
    endtask

    initial begin
        $dumpfile("tb_param_counter.vcd");
        $dumpvars(0, tb_param_counter);

        $display("--------------------------------------------------------------------------");
        $display("  Time    | rst_n | en | load | clear | count | overflow | Check / Event");
        $display("--------------------------------------------------------------------------");

        rst_n    = 1'b0;
        en       = 1'b0;
        clear    = 1'b0;
        load     = 1'b0;
        load_val = 8'd0;

        @(posedge clk); #1;
        check_eq(count, 8'd0, "Reset clears count -> 0");

        // Count 5 cycles
        rst_n = 1'b1;
        en    = 1'b1;
        repeat (5) begin
            @(posedge clk); #1;
        end
        check_eq(count, 8'd5, "Count 5 cycles -> 5");

        // Hold when en=0
        en = 1'b0;
        repeat (3) @(posedge clk);
        #1;
        check_eq(count, 8'd5, "Hold 3 cycles (en=0) -> 5");

        // Load 254 and verify wrap-around + overflow
        load     = 1'b1;
        load_val = 8'd254;
        @(posedge clk); #1;
        load = 1'b0;
        check_eq(count, 8'd254, "Parallel load 254");

        en = 1'b1;
        @(posedge clk); #1;
        check_eq(count, 8'd255, "Increment -> 255 (overflow=1)");
        if (overflow !== 1'b1) begin
            $display("FAIL: overflow should assert at 255 with en=1");
            errors++;
        end

        @(posedge clk); #1;
        check_eq(count, 8'd0, "Wrap around 255 -> 0");

        // Clear
        @(posedge clk); #1;
        clear = 1'b1;
        @(posedge clk); #1;
        clear = 1'b0;
        check_eq(count, 8'd0, "Synchronous clear -> 0");

        $display("--------------------------------------------------------------------------");
        if (errors == 0) begin
            $display("PASS: tb_param_counter all checks passed!");
        end else begin
            $display("FAIL: tb_param_counter failed with %0d errors", errors);
            $fatal(1);
        end
        $finish;
    end
endmodule
