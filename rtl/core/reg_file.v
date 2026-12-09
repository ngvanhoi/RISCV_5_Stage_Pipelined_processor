// RV32I 32x32 General Purpose Register File
// - x0 hardwired to 0
// - Synchronous active-low reset (simulation/synthesis identical)
// - Internal WB -> ID write-through bypass for 0-cycle RAW hazard at distance 3
module reg_file (
    input         clk,
    input         rst_n,
    input  [4:0]  rs1_addr,
    input  [4:0]  rs2_addr,
    input  [4:0]  rd_addr,
    input  [31:0] rd_wdata,
    input         rd_we,
    output [31:0] rs1_rdata,
    output [31:0] rs2_rdata
);
    reg [31:0] regs [1:31];
    integer i;

    assign rs1_rdata = (rs1_addr == 5'd0) ? 32'd0 :
                       (rd_we && (rd_addr == rs1_addr)) ? rd_wdata :
                       regs[rs1_addr];

    assign rs2_rdata = (rs2_addr == 5'd0) ? 32'd0 :
                       (rd_we && (rd_addr == rs2_addr)) ? rd_wdata :
                       regs[rs2_addr];

    always @(posedge clk) begin
        if (!rst_n) begin
            for (i = 1; i < 32; i = i + 1) begin
                regs[i] <= 32'd0;
            end
        end else if (rd_we && (rd_addr != 5'd0)) begin
            regs[rd_addr] <= rd_wdata;
        end
    end

endmodule
