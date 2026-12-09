// RV32I Main & ALU Controller (37/40 base instructions; illegal opcodes -> NOP)
// - Generates use_rs1_d / use_rs2_d to prevent false forwarding (LUI/AUIPC/JAL) and false stalls
// - Generates jump_reg_d (JALR) and pc_as_srca_d (AUIPC) explicitly
// - Zero X-propagation on default branches
module controller (
    input  [6:0] opcode,
    input  [2:0] funct3,
    input        funct7b5,
    output reg       reg_write_d,
    output reg       mem_read_d,
    output reg       mem_write_d,
    output reg       alu_src_d,
    output reg       branch_d,
    output reg       jump_d,
    output reg       jump_reg_d,
    output reg       pc_as_srca_d,
    output reg       use_rs1_d,
    output reg       use_rs2_d,
    output reg [1:0] result_src_d,  // 00: ALU, 01: Mem, 10: PC+4
    output reg [2:0] imm_src_d,     // 000: I, 001: S, 010: B, 011: J, 100: U
    output reg [3:0] alu_ctrl_d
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

    localparam [1:0] ALUOP_ADD   = 2'b00;
    localparam [1:0] ALUOP_BR    = 2'b01;
    localparam [1:0] ALUOP_OP    = 2'b10;
    localparam [1:0] ALUOP_UTYPE = 2'b11;

    reg [1:0] alu_op;

    always @(*) begin
        // Safe NOP defaults (zero side-effects, no X)
        reg_write_d  = 1'b0;
        mem_read_d   = 1'b0;
        mem_write_d  = 1'b0;
        alu_src_d    = 1'b0;
        branch_d     = 1'b0;
        jump_d       = 1'b0;
        jump_reg_d   = 1'b0;
        pc_as_srca_d = 1'b0;
        use_rs1_d    = 1'b0;
        use_rs2_d    = 1'b0;
        result_src_d = 2'b00;
        imm_src_d    = 3'b000;
        alu_op       = ALUOP_ADD;

        case (opcode)
            7'b0000011: begin // Load (LB, LH, LW, LBU, LHU)
                reg_write_d  = 1'b1;
                mem_read_d   = 1'b1;
                alu_src_d    = 1'b1;
                use_rs1_d    = 1'b1;
                result_src_d = 2'b01;
                imm_src_d    = 3'b000;
                alu_op       = ALUOP_ADD;
            end
            7'b0100011: begin // Store (SB, SH, SW)
                mem_write_d  = 1'b1;
                alu_src_d    = 1'b1;
                use_rs1_d    = 1'b1;
                use_rs2_d    = 1'b1;
                imm_src_d    = 3'b001;
                alu_op       = ALUOP_ADD;
            end
            7'b0110011: begin // R-Type ALU
                reg_write_d  = 1'b1;
                use_rs1_d    = 1'b1;
                use_rs2_d    = 1'b1;
                alu_op       = ALUOP_OP;
            end
            7'b0010011: begin // I-Type ALU
                reg_write_d  = 1'b1;
                alu_src_d    = 1'b1;
                use_rs1_d    = 1'b1;
                imm_src_d    = 3'b000;
                alu_op       = ALUOP_OP;
            end
            7'b1100011: begin // B-Type Branch
                branch_d     = 1'b1;
                use_rs1_d    = 1'b1;
                use_rs2_d    = 1'b1;
                imm_src_d    = 3'b010;
                alu_op       = ALUOP_BR;
            end
            7'b1101111: begin // JAL
                reg_write_d  = 1'b1;
                jump_d       = 1'b1;
                result_src_d = 2'b10;
                imm_src_d    = 3'b011;
                alu_op       = ALUOP_ADD;
            end
            7'b1100111: begin // JALR
                reg_write_d  = 1'b1;
                jump_d       = 1'b1;
                jump_reg_d   = 1'b1;
                alu_src_d    = 1'b1;
                use_rs1_d    = 1'b1;
                result_src_d = 2'b10;
                imm_src_d    = 3'b000;
                alu_op       = ALUOP_ADD;
            end
            7'b0110111: begin // LUI
                reg_write_d  = 1'b1;
                alu_src_d    = 1'b1;
                imm_src_d    = 3'b100;
                alu_op       = ALUOP_UTYPE;
            end
            7'b0010111: begin // AUIPC
                reg_write_d  = 1'b1;
                alu_src_d    = 1'b1;
                pc_as_srca_d = 1'b1;
                imm_src_d    = 3'b100;
                alu_op       = ALUOP_UTYPE;
            end
            default: begin
                // Illegal or unimplemented instruction -> NOP
            end
        endcase
    end

    wire rtype_sub = funct7b5 & opcode[5];

    always @(*) begin
        case (alu_op)
            ALUOP_ADD: alu_ctrl_d = ALU_ADD;
            ALUOP_BR:  alu_ctrl_d = ALU_SUB;
            ALUOP_OP: begin
                case (funct3)
                    3'b000:  alu_ctrl_d = rtype_sub ? ALU_SUB : ALU_ADD;
                    3'b001:  alu_ctrl_d = ALU_SLL;
                    3'b010:  alu_ctrl_d = ALU_SLT;
                    3'b011:  alu_ctrl_d = ALU_SLTU;
                    3'b100:  alu_ctrl_d = ALU_XOR;
                    3'b101:  alu_ctrl_d = funct7b5 ? ALU_SRA : ALU_SRL;
                    3'b110:  alu_ctrl_d = ALU_OR;
                    3'b111:  alu_ctrl_d = ALU_AND;
                    default: alu_ctrl_d = ALU_ADD;
                endcase
            end
            ALUOP_UTYPE: alu_ctrl_d = opcode[5] ? ALU_LUI : ALU_AUIPC;
            default:     alu_ctrl_d = ALU_ADD;
        endcase
    end

endmodule
