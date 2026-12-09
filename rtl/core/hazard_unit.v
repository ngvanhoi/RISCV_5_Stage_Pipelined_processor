// RV32I Pipeline Hazard Unit
// - Pure always @(*) combinational logic (no missing sensitivity signals)
// - Uses use_rs1_e / use_rs1_d / use_rs2_d to prevent false forwarding on AUIPC/LUI/JAL
//   and false Load-Use stalls on I/U/J-type or LW x0
module hazard_unit (
    input  [4:0] rs1_d,
    input  [4:0] rs2_d,
    input        use_rs1_d,
    input        use_rs2_d,
    input  [4:0] rs1_e,
    input  [4:0] rs2_e,
    input        use_rs1_e,
    input  [4:0] rd_e,
    input        mem_read_e,
    input  [4:0] rd_m,
    input        reg_write_m,
    input  [4:0] rd_w,
    input        reg_write_w,
    input        pc_src_e,
    input        global_stall,
    output reg [1:0] forward_a_e,
    output reg [1:0] forward_b_e,
    output           lw_stall,
    output           stall_f,
    output           stall_d,
    output           flush_d,
    output           flush_e
);
    // EX operand A forwarding (MEM has higher priority than WB)
    always @(*) begin
        if (use_rs1_e && reg_write_m && (rd_m != 5'd0) && (rs1_e == rd_m)) begin
            forward_a_e = 2'b10;
        end else if (use_rs1_e && reg_write_w && (rd_w != 5'd0) && (rs1_e == rd_w)) begin
            forward_a_e = 2'b01;
        end else begin
            forward_a_e = 2'b00;
        end
    end

    // EX operand B / Store data forwarding
    always @(*) begin
        if (reg_write_m && (rd_m != 5'd0) && (rs2_e == rd_m)) begin
            forward_b_e = 2'b10;
        end else if (reg_write_w && (rd_w != 5'd0) && (rs2_e == rd_w)) begin
            forward_b_e = 2'b01;
        end else begin
            forward_b_e = 2'b00;
        end
    end

    // Load-Use hazard stall (only when RdE != x0 and ID instruction actually reads RdE)
    assign lw_stall = mem_read_e && (rd_e != 5'd0) &&
                      ((use_rs1_d && (rs1_d == rd_e)) ||
                       (use_rs2_d && (rs2_d == rd_e)));

    assign stall_f = lw_stall | global_stall;
    assign stall_d = lw_stall | global_stall;
    assign flush_d = pc_src_e && !global_stall;
    assign flush_e = (lw_stall | pc_src_e) && !global_stall;

endmodule
