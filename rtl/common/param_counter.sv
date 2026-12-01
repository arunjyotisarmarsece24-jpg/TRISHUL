// ============================================================================
// TRISHUL — Parameterized Synchronous Counter
// Clean synthesizable SystemVerilog (Icarus Verilog -g2012, Vivado, OpenLane)
// ============================================================================
`timescale 1ns/1ps

module param_counter #(
    parameter int WIDTH = 32
) (
    input  logic             clk,
    input  logic             rst_n,    // Active-low synchronous reset
    input  logic             en,       // Count enable
    input  logic             clear,    // Synchronous clear to 0
    input  logic             load,     // Synchronous parallel load
    input  logic [WIDTH-1:0] load_val,
    output logic [WIDTH-1:0] count,
    output logic             overflow  // High when count is all-1s and en=1
);

    always_ff @(posedge clk) begin
        if (!rst_n || clear) begin
            count <= {WIDTH{1'b0}};
        end else if (load) begin
            count <= load_val;
        end else if (en) begin
            count <= count + {{(WIDTH-1){1'b0}}, 1'b1};
        end
    end

    assign overflow = en && (&count);

endmodule
