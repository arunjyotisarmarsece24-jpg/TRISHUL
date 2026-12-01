// ============================================================================
// TRISHUL — Synthesizable RISC-V RV32I Processor Core
// Multi-cycle deterministic RV32I core with unified 32-bit MMIO bus.
// Designed for Xilinx Spartan-7 FPGA, Icarus Verilog verification, and ASIC.
// ============================================================================
`timescale 1ns/1ps

module trishul_rv32i_core #(
    parameter logic [31:0] RESET_PC = 32'h0000_0000
) (
    input  logic        clk,
    input  logic        rst_n,
    // Unified instruction / data / MMIO bus
    output logic        mem_valid,
    output logic        mem_we,
    output logic [3:0]  mem_wstrb,
    output logic [31:0] mem_addr,
    output logic [31:0] mem_wdata,
    input  logic [31:0] mem_rdata,
    input  logic        mem_ready,
    // Debug / telemetry
    output logic [31:0] dbg_pc,
    output logic [31:0] dbg_insn_count
);
    // RV32I Opcodes
    localparam logic [6:0] OP_LUI    = 7'b0110111;
    localparam logic [6:0] OP_AUIPC  = 7'b0010111;
    localparam logic [6:0] OP_JAL    = 7'b1101111;
    localparam logic [6:0] OP_JALR   = 7'b1100111;
    localparam logic [6:0] OP_BRANCH = 7'b1100011;
    localparam logic [6:0] OP_LOAD   = 7'b0000011;
    localparam logic [6:0] OP_STORE  = 7'b0100011;
    localparam logic [6:0] OP_IMM    = 7'b0010011;
    localparam logic [6:0] OP_REG    = 7'b0110011;

    typedef enum logic [1:0] {
        ST_FETCH  = 2'd0,
        ST_EXEC   = 2'd1,
        ST_MEM    = 2'd2
    } state_t;

    state_t state;

    logic [31:0] pc;
    logic [31:0] ir;
    logic [31:0] regfile [0:31];

    // Decoded fields from IR
    logic [6:0] opcode;
    logic [4:0] rd, rs1, rs2;
    logic [2:0] funct3;
    logic [6:0] funct7;

    assign opcode = ir[6:0];
    assign rd     = ir[11:7];
    assign funct3 = ir[14:12];
    assign rs1    = ir[19:15];
    assign rs2    = ir[24:20];
    assign funct7 = ir[31:25];

    // Immediates
    logic [31:0] imm_i, imm_s, imm_b, imm_u, imm_j;
    assign imm_i = {{20{ir[31]}}, ir[31:20]};
    assign imm_s = {{20{ir[31]}}, ir[31:25], ir[11:7]};
    assign imm_b = {{19{ir[31]}}, ir[31], ir[7], ir[30:25], ir[11:8], 1'b0};
    assign imm_u = {ir[31:12], 12'd0};
    assign imm_j = {{11{ir[31]}}, ir[31], ir[19:12], ir[20], ir[30:21], 1'b0};

    // Register reads (x0 hardwired to 0)
    logic [31:0] r1_val, r2_val;
    assign r1_val = (rs1 == 5'd0) ? 32'd0 : regfile[rs1];
    assign r2_val = (rs2 == 5'd0) ? 32'd0 : regfile[rs2];

    // ALU
    logic [31:0] alu_b;
    logic [31:0] alu_res;
    logic [4:0]  shamt;
    logic        is_sub_or_sra;

    assign alu_b = (opcode == OP_IMM) ? imm_i : r2_val;
    assign shamt = alu_b[4:0];
    assign is_sub_or_sra = (opcode == OP_REG) ? funct7[5] : (funct3 == 3'b101 && funct7[5]);

    always_comb begin
        case (funct3)
            3'b000: alu_res = is_sub_or_sra ? (r1_val - alu_b) : (r1_val + alu_b);
            3'b001: alu_res = r1_val << shamt;
            3'b010: alu_res = ($signed(r1_val) < $signed(alu_b)) ? 32'd1 : 32'd0;
            3'b011: alu_res = (r1_val < alu_b) ? 32'd1 : 32'd0;
            3'b100: alu_res = r1_val ^ alu_b;
            3'b101: alu_res = is_sub_or_sra ? $unsigned($signed(r1_val) >>> shamt) : (r1_val >> shamt);
            3'b110: alu_res = r1_val | alu_b;
            3'b111: alu_res = r1_val & alu_b;
            default: alu_res = 32'd0;
        endcase
    end

    // Branch comparator
    logic take_branch;
    always_comb begin
        case (funct3)
            3'b000: take_branch = (r1_val == r2_val);
            3'b001: take_branch = (r1_val != r2_val);
            3'b100: take_branch = ($signed(r1_val) < $signed(r2_val));
            3'b101: take_branch = ($signed(r1_val) >= $signed(r2_val));
            3'b110: take_branch = (r1_val < r2_val);
            3'b111: take_branch = (r1_val >= r2_val);
            default: take_branch = 1'b0;
        endcase
    end

    // Effective memory address for load/store
    logic [31:0] eff_addr;
    logic [31:0] eff_addr_aligned;
    assign eff_addr         = (opcode == OP_STORE) ? (r1_val + imm_s) : (r1_val + imm_i);
    assign eff_addr_aligned = {eff_addr[31:2], 2'b00};

    // Bus outputs
    always_comb begin
        mem_valid = 1'b0;
        mem_we    = 1'b0;
        mem_wstrb = 4'b0000;
        mem_addr  = pc;
        mem_wdata = 32'd0;

        if (state == ST_FETCH) begin
            mem_valid = 1'b1;
            mem_addr  = pc;
        end else if (state == ST_MEM) begin
            mem_valid = 1'b1;
            mem_addr  = eff_addr_aligned;
            if (opcode == OP_STORE) begin
                mem_we    = 1'b1;
                mem_wstrb = 4'b1111;
                mem_wdata = r2_val;
            end
        end
    end

    integer i;
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state          <= ST_FETCH;
            pc             <= RESET_PC;
            ir             <= 32'h0000_0013; // NOP
            dbg_insn_count <= 32'd0;
            for (i = 0; i < 32; i = i + 1) begin
                regfile[i] <= 32'd0;
            end
        end else begin
            case (state)
                ST_FETCH: begin
                    if (mem_ready) begin
                        ir    <= mem_rdata;
                        state <= ST_EXEC;
                    end
                end

                ST_EXEC: begin
                    case (opcode)
                        OP_LUI: begin
                            if (rd != 5'd0) regfile[rd] <= imm_u;
                            pc             <= pc + 32'd4;
                            dbg_insn_count <= dbg_insn_count + 32'd1;
                            state          <= ST_FETCH;
                        end
                        OP_AUIPC: begin
                            if (rd != 5'd0) regfile[rd] <= pc + imm_u;
                            pc             <= pc + 32'd4;
                            dbg_insn_count <= dbg_insn_count + 32'd1;
                            state          <= ST_FETCH;
                        end
                        OP_JAL: begin
                            if (rd != 5'd0) regfile[rd] <= pc + 32'd4;
                            pc             <= pc + imm_j;
                            dbg_insn_count <= dbg_insn_count + 32'd1;
                            state          <= ST_FETCH;
                        end
                        OP_JALR: begin
                            if (rd != 5'd0) regfile[rd] <= pc + 32'd4;
                            pc             <= (r1_val + imm_i) & ~32'd1;
                            dbg_insn_count <= dbg_insn_count + 32'd1;
                            state          <= ST_FETCH;
                        end
                        OP_BRANCH: begin
                            pc             <= take_branch ? (pc + imm_b) : (pc + 32'd4);
                            dbg_insn_count <= dbg_insn_count + 32'd1;
                            state          <= ST_FETCH;
                        end
                        OP_IMM, OP_REG: begin
                            if (rd != 5'd0) regfile[rd] <= alu_res;
                            pc             <= pc + 32'd4;
                            dbg_insn_count <= dbg_insn_count + 32'd1;
                            state          <= ST_FETCH;
                        end
                        OP_LOAD, OP_STORE: begin
                            state <= ST_MEM;
                        end
                        default: begin
                            // Unsupported opcode treated as NOP advance
                            pc             <= pc + 32'd4;
                            dbg_insn_count <= dbg_insn_count + 32'd1;
                            state          <= ST_FETCH;
                        end
                    endcase
                end

                ST_MEM: begin
                    if (mem_ready) begin
                        if (opcode == OP_LOAD && rd != 5'd0) begin
                            regfile[rd] <= mem_rdata;
                        end
                        pc             <= pc + 32'd4;
                        dbg_insn_count <= dbg_insn_count + 32'd1;
                        state          <= ST_FETCH;
                    end
                end

                default: state <= ST_FETCH;
            endcase
        end
    end

    assign dbg_pc = pc;

endmodule
