// RV32I 5-Stage Pipelined Processor Core with Native OBI v1.2 Interfaces
module riscv_core (
    input         clk,
    input         rst_n,

    // Instruction OBI v1.2 Master
    output        i_req,
    input         i_gnt,
    output [31:0] i_addr,
    input         i_rvalid,
    input  [31:0] i_rdata,

    // Data OBI v1.2 Master
    output        d_req,
    input         d_gnt,
    output        d_we,
    output [3:0]  d_be,
    output [31:0] d_addr,
    output [31:0] d_wdata,
    input         d_rvalid,
    input  [31:0] d_rdata
);
    wire [6:0]  opcode_d;
    wire [2:0]  funct3_ctrl_d;
    wire        funct7b5_d;
    wire        reg_write_d, mem_read_d, mem_write_d, alu_src_d;
    wire        branch_d, jump_d, jump_reg_d, pc_as_srca_d;
    wire        use_rs1_d, use_rs2_d;
    wire [1:0]  result_src_d;
    wire [2:0]  imm_src_d;
    wire [3:0]  alu_ctrl_d;

    wire [4:0]  rs1_d, rs2_d, rs1_e, rs2_e, rd_e, rd_m, rd_w;
    wire        use_rs1_e, mem_read_e, reg_write_m, reg_write_w;
    wire        pc_src_e, global_stall;
    wire [1:0]  forward_a_e, forward_b_e;
    wire        lw_stall, flush_e;
    /* verilator lint_off UNUSEDSIGNAL */
    wire        stall_f, stall_d, flush_d;
    /* verilator lint_on UNUSEDSIGNAL */

    controller u_controller (
        .opcode       (opcode_d),
        .funct3       (funct3_ctrl_d),
        .funct7b5     (funct7b5_d),
        .reg_write_d  (reg_write_d),
        .mem_read_d   (mem_read_d),
        .mem_write_d  (mem_write_d),
        .alu_src_d    (alu_src_d),
        .branch_d     (branch_d),
        .jump_d       (jump_d),
        .jump_reg_d   (jump_reg_d),
        .pc_as_srca_d (pc_as_srca_d),
        .use_rs1_d    (use_rs1_d),
        .use_rs2_d    (use_rs2_d),
        .result_src_d (result_src_d),
        .imm_src_d    (imm_src_d),
        .alu_ctrl_d   (alu_ctrl_d)
    );

    hazard_unit u_hazard_unit (
        .rs1_d        (rs1_d),
        .rs2_d        (rs2_d),
        .use_rs1_d    (use_rs1_d),
        .use_rs2_d    (use_rs2_d),
        .rs1_e        (rs1_e),
        .rs2_e        (rs2_e),
        .use_rs1_e    (use_rs1_e),
        .rd_e         (rd_e),
        .mem_read_e   (mem_read_e),
        .rd_m         (rd_m),
        .reg_write_m  (reg_write_m),
        .rd_w         (rd_w),
        .reg_write_w  (reg_write_w),
        .pc_src_e     (pc_src_e),
        .global_stall (global_stall),
        .forward_a_e  (forward_a_e),
        .forward_b_e  (forward_b_e),
        .lw_stall     (lw_stall),
        .stall_f      (stall_f),
        .stall_d      (stall_d),
        .flush_d      (flush_d),
        .flush_e      (flush_e)
    );

    datapath u_datapath (
        .clk          (clk),
        .rst_n        (rst_n),
        .i_req        (i_req),
        .i_gnt        (i_gnt),
        .i_addr       (i_addr),
        .i_rvalid     (i_rvalid),
        .i_rdata      (i_rdata),
        .d_req        (d_req),
        .d_gnt        (d_gnt),
        .d_we         (d_we),
        .d_be         (d_be),
        .d_addr       (d_addr),
        .d_wdata      (d_wdata),
        .d_rvalid     (d_rvalid),
        .d_rdata      (d_rdata),
        .opcode_d     (opcode_d),
        .funct3_ctrl_d(funct3_ctrl_d),
        .funct7b5_d   (funct7b5_d),
        .reg_write_d  (reg_write_d),
        .mem_read_d   (mem_read_d),
        .mem_write_d  (mem_write_d),
        .alu_src_d    (alu_src_d),
        .branch_d     (branch_d),
        .jump_d       (jump_d),
        .jump_reg_d   (jump_reg_d),
        .pc_as_srca_d (pc_as_srca_d),
        .use_rs1_d    (use_rs1_d),
        .result_src_d (result_src_d),
        .imm_src_d    (imm_src_d),
        .alu_ctrl_d   (alu_ctrl_d),
        .rs1_d        (rs1_d),
        .rs2_d        (rs2_d),
        .rs1_e        (rs1_e),
        .rs2_e        (rs2_e),
        .use_rs1_e    (use_rs1_e),
        .rd_e         (rd_e),
        .mem_read_e   (mem_read_e),
        .rd_m         (rd_m),
        .reg_write_m  (reg_write_m),
        .rd_w         (rd_w),
        .reg_write_w  (reg_write_w),
        .pc_src_e     (pc_src_e),
        .global_stall (global_stall),
        .forward_a_e  (forward_a_e),
        .forward_b_e  (forward_b_e),
        .lw_stall     (lw_stall),
        .flush_e      (flush_e)
    );

endmodule
