// RV32I ALU & Branch Comparator
// - Pure combinational logic using blocking assignments ('=') only
// - No unintended latches, no X-propagation
module alu (
    input  [31:0] src_a,
    input  [31:0] src_b,
    input  [3:0]  alu_ctrl,
    input  [2:0]  funct3,
    input         branch_en,
    output reg [31:0] alu_result,
    output reg        branch_taken
);
    localparam [3:0] ALU_ADD   = 4'b0000;
    localparam [3:0] ALU_SUB   = 4'b0001;
    localparam [3:0] ALU_AND   = 4'b0010;
    localparam [3:0] ALU_OR    = 4'b0011;
    localparam [3:0] ALU_XOR   = 4'b0100;
    localparam [3:0] ALU_SLT   = 4'b0101;
    localparam [3:0] ALU_SLTU  = 4'b0110;
    localparam [3:0] ALU_SLL   = 4'b0111;
    localparam [3:0] ALU_SRL   = 4'b1000;
    localparam [3:0] ALU_SRA   = 4'b1001;
    localparam [3:0] ALU_LUI   = 4'b1010;
    localparam [3:0] ALU_AUIPC = 4'b1011;

    wire signed [31:0] signed_a = $signed(src_a);
    wire signed [31:0] signed_b = $signed(src_b);
    wire               slt_bit  = (signed_a < signed_b);
    wire               sltu_bit = (src_a < src_b);
    wire [4:0]         shamt    = src_b[4:0];

    always @(*) begin
        case (alu_ctrl)
            ALU_ADD:   alu_result = src_a + src_b;
            ALU_SUB:   alu_result = src_a - src_b;
            ALU_AND:   alu_result = src_a & src_b;
            ALU_OR:    alu_result = src_a | src_b;
            ALU_XOR:   alu_result = src_a ^ src_b;
            ALU_SLT:   alu_result = {31'd0, slt_bit};
            ALU_SLTU:  alu_result = {31'd0, sltu_bit};
            ALU_SLL:   alu_result = src_a << shamt;
            ALU_SRL:   alu_result = src_a >> shamt;
            ALU_SRA:   alu_result = $unsigned(signed_a >>> shamt);
            ALU_LUI:   alu_result = src_b;
            ALU_AUIPC: alu_result = src_a + src_b;
            default:   alu_result = 32'd0;
        endcase
    end

    always @(*) begin
        if (branch_en) begin
            case (funct3)
                3'b000:  branch_taken = (src_a == src_b);  // BEQ
                3'b001:  branch_taken = (src_a != src_b);  // BNE
                3'b100:  branch_taken = slt_bit;           // BLT
                3'b101:  branch_taken = !slt_bit;          // BGE
                3'b110:  branch_taken = sltu_bit;          // BLTU
                3'b111:  branch_taken = !sltu_bit;         // BGEU
                default: branch_taken = 1'b0;
            endcase
        end else begin
            branch_taken = 1'b0;
        end
    end

endmodule
