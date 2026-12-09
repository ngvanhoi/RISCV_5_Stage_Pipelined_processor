// RV32I 5-Stage Pipelined Datapath with Native OBI v1.2 Master Interfaces
// - IF stage: 1-cycle synchronous fetch (CPI=1.0 on hit), 1-entry Skid Buffer + Kill flag
// - EX stage: Forwarding Mux (with PC+4 from MEM for JAL/JALR), JALR forwarding + LSB clear
// - MEM->WB: D-OBI request in MEM, response & Load sign/zero-extend in WB (CPI=1.0 on hit)
module datapath (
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
    input  [31:0] d_rdata,

    // Controller interface (ID stage)
    output [6:0]  opcode_d,
    output [2:0]  funct3_ctrl_d,
    output        funct7b5_d,
    input         reg_write_d,
    input         mem_read_d,
    input         mem_write_d,
    input         alu_src_d,
    input         branch_d,
    input         jump_d,
    input         jump_reg_d,
    input         pc_as_srca_d,
    input         use_rs1_d,
    input  [1:0]  result_src_d,
    input  [2:0]  imm_src_d,
    input  [3:0]  alu_ctrl_d,

    // Hazard unit interface
    output [4:0]  rs1_d,
    output [4:0]  rs2_d,
    output [4:0]  rs1_e,
    output [4:0]  rs2_e,
    output        use_rs1_e,
    output [4:0]  rd_e,
    output        mem_read_e,
    output [4:0]  rd_m,
    output        reg_write_m,
    output [4:0]  rd_w,
    output        reg_write_w,
    output        pc_src_e,
    output        global_stall,
    input  [1:0]  forward_a_e,
    input  [1:0]  forward_b_e,
    input         lw_stall,
    input         flush_e
);
    localparam [31:0] INSTR_NOP = 32'h0000_0013; // addi x0, x0, 0

    // =========================================================================
    // 1. IF Stage & OBI Instruction Fetch Control
    // =========================================================================
    reg  [31:0] pc_f;
    reg         i_outstanding;
    reg  [31:0] pc_inflight;
    reg         if_kill;
    reg         if_buf_valid;
    reg  [31:0] if_buf_instr;
    reg  [31:0] if_buf_pc;

    wire i_resp_pending = i_outstanding && !i_rvalid;
    wire if_resp_valid  = i_rvalid && !if_kill;
    wire if_instr_ready = if_buf_valid || if_resp_valid;

    // D-OBI wait signals (declared early for stall coordination)
    reg         d_outstanding;
    reg         d_req_sent_m;
    reg         d_buf_valid;
    reg  [31:0] d_buf_rdata;
    reg         mem_read_m_r;
    reg         mem_write_m_r;

    wire is_mem_op_m    = mem_read_m_r | mem_write_m_r;
    wire d_resp_pending = d_outstanding && !d_rvalid;

    assign d_req = is_mem_op_m && !d_resp_pending && !d_req_sent_m;
    wire dmem_wait = d_resp_pending || (d_req && !d_gnt);

    // Issue I-OBI request when no response is pending and skid buffer is free
    assign i_req  = !i_resp_pending && !if_buf_valid && !lw_stall && !d_resp_pending;
    assign i_addr = pc_f;

    wire imem_wait = i_resp_pending || (i_req && !i_gnt);
    assign global_stall = imem_wait | dmem_wait;

    // Next-cycle instruction & PC entering ID stage
    wire [31:0] pc_d       = if_buf_valid ? if_buf_pc    : pc_inflight;
    wire [31:0] pc_plus4_d = pc_d + 32'd4;
    wire [31:0] instr_d    = if_instr_ready ? (if_buf_valid ? if_buf_instr : i_rdata) : INSTR_NOP;

    assign opcode_d      = instr_d[6:0];
    assign funct3_ctrl_d = instr_d[14:12];
    assign funct7b5_d    = instr_d[30];

    // EX branch/jump target (computed in EX stage below)
    wire [31:0] pc_target_e;

    always @(posedge clk) begin
        if (!rst_n) begin
            pc_f          <= 32'd0;
            i_outstanding <= 1'b0;
            pc_inflight   <= 32'd0;
            if_kill       <= 1'b0;
            if_buf_valid  <= 1'b0;
            if_buf_instr  <= INSTR_NOP;
            if_buf_pc     <= 32'd0;
        end else begin
            // Track I-OBI outstanding transaction
            if (i_req && i_gnt) begin
                i_outstanding <= 1'b1;
                pc_inflight   <= pc_f;
            end else if (i_rvalid) begin
                i_outstanding <= 1'b0;
            end

            // Update PC: branch/jump has priority over sequential fetch
            if (pc_src_e && !global_stall) begin
                pc_f <= pc_target_e;
            end else if (i_req && i_gnt) begin
                pc_f <= pc_f + 32'd4;
            end

            // Kill flag: discard in-flight fetch if branch/jump taken
            if (pc_src_e && !global_stall) begin
                if_kill <= (i_req && i_gnt) || i_resp_pending;
            end else if (i_rvalid) begin
                if_kill <= 1'b0;
            end

            // 1-entry Skid Buffer: preserve arriving instruction if ID cannot advance
            if (pc_src_e && !global_stall) begin
                if_buf_valid <= 1'b0;
            end else if (if_resp_valid && (lw_stall || global_stall)) begin
                if_buf_valid <= 1'b1;
                if_buf_instr <= i_rdata;
                if_buf_pc    <= pc_inflight;
            end else if (!lw_stall && !global_stall) begin
                if_buf_valid <= 1'b0;
            end
        end
    end

    // =========================================================================
    // 2. ID Stage: Immediate Generator & Register File
    // =========================================================================
    assign rs1_d = instr_d[19:15];
    assign rs2_d = instr_d[24:20];
    wire [4:0]  rd_d     = instr_d[11:7];
    wire [2:0]  funct3_d = instr_d[14:12];

    reg [31:0] imm_ext_d;
    always @(*) begin
        case (imm_src_d)
            3'b000:  imm_ext_d = {{20{instr_d[31]}}, instr_d[31:20]};                                   // I-type
            3'b001:  imm_ext_d = {{20{instr_d[31]}}, instr_d[31:25], instr_d[11:7]};                    // S-type
            3'b010:  imm_ext_d = {{20{instr_d[31]}}, instr_d[7], instr_d[30:25], instr_d[11:8], 1'b0};  // B-type
            3'b011:  imm_ext_d = {{12{instr_d[31]}}, instr_d[19:12], instr_d[20], instr_d[30:21], 1'b0};// J-type
            3'b100:  imm_ext_d = {instr_d[31:12], 12'd0};                                               // U-type
            default: imm_ext_d = 32'd0;
        endcase
    end

    wire [31:0] rd1_d, rd2_d;
    wire [31:0] result_w;

    reg_file u_reg_file (
        .clk       (clk),
        .rst_n     (rst_n),
        .rs1_addr  (rs1_d),
        .rs2_addr  (rs2_d),
        .rd_addr   (rd_w),
        .rd_wdata  (result_w),
        .rd_we     (reg_write_w && !global_stall),
        .rs1_rdata (rd1_d),
        .rs2_rdata (rd2_d)
    );

    // =========================================================================
    // 3. ID/EX Pipeline Register & EX Stage
    // =========================================================================
    reg        reg_write_e_r, mem_read_e_r, mem_write_e_r, alu_src_e_r;
    reg        branch_e_r, jump_e_r, jump_reg_e_r, pc_as_srca_e_r, use_rs1_e_r;
    reg [1:0]  result_src_e_r;
    reg [3:0]  alu_ctrl_e_r;
    reg [2:0]  funct3_e_r;
    reg [4:0]  rs1_e_r, rs2_e_r, rd_e_r;
    reg [31:0] pc_e_r, pc_plus4_e_r, imm_ext_e_r, rd1_e_r, rd2_e_r;

    assign rs1_e      = rs1_e_r;
    assign rs2_e      = rs2_e_r;
    assign use_rs1_e  = use_rs1_e_r;
    assign rd_e       = rd_e_r;
    assign mem_read_e = mem_read_e_r;

    always @(posedge clk) begin
        if (!rst_n) begin
            reg_write_e_r  <= 1'b0;
            mem_read_e_r   <= 1'b0;
            mem_write_e_r  <= 1'b0;
            alu_src_e_r    <= 1'b0;
            branch_e_r     <= 1'b0;
            jump_e_r       <= 1'b0;
            jump_reg_e_r   <= 1'b0;
            pc_as_srca_e_r <= 1'b0;
            use_rs1_e_r    <= 1'b0;
            result_src_e_r <= 2'b00;
            alu_ctrl_e_r   <= 4'b0000;
            funct3_e_r     <= 3'b000;
            rs1_e_r        <= 5'd0;
            rs2_e_r        <= 5'd0;
            rd_e_r         <= 5'd0;
            pc_e_r         <= 32'd0;
            pc_plus4_e_r   <= 32'd0;
            imm_ext_e_r    <= 32'd0;
            rd1_e_r        <= 32'd0;
            rd2_e_r        <= 32'd0;
        end else if (!global_stall) begin
            if (flush_e) begin
                reg_write_e_r  <= 1'b0;
                mem_read_e_r   <= 1'b0;
                mem_write_e_r  <= 1'b0;
                alu_src_e_r    <= 1'b0;
                branch_e_r     <= 1'b0;
                jump_e_r       <= 1'b0;
                jump_reg_e_r   <= 1'b0;
                pc_as_srca_e_r <= 1'b0;
                use_rs1_e_r    <= 1'b0;
                result_src_e_r <= 2'b00;
                alu_ctrl_e_r   <= 4'b0000;
                funct3_e_r     <= 3'b000;
                rs1_e_r        <= 5'd0;
                rs2_e_r        <= 5'd0;
                rd_e_r         <= 5'd0;
                pc_e_r         <= 32'd0;
                pc_plus4_e_r   <= 32'd0;
                imm_ext_e_r    <= 32'd0;
                rd1_e_r        <= 32'd0;
                rd2_e_r        <= 32'd0;
            end else begin
                reg_write_e_r  <= reg_write_d;
                mem_read_e_r   <= mem_read_d;
                mem_write_e_r  <= mem_write_d;
                alu_src_e_r    <= alu_src_d;
                branch_e_r     <= branch_d;
                jump_e_r       <= jump_d;
                jump_reg_e_r   <= jump_reg_d;
                pc_as_srca_e_r <= pc_as_srca_d;
                use_rs1_e_r    <= use_rs1_d;
                result_src_e_r <= result_src_d;
                alu_ctrl_e_r   <= alu_ctrl_d;
                funct3_e_r     <= funct3_d;
                rs1_e_r        <= rs1_d;
                rs2_e_r        <= rs2_d;
                rd_e_r         <= rd_d;
                pc_e_r         <= pc_d;
                pc_plus4_e_r   <= pc_plus4_d;
                imm_ext_e_r    <= imm_ext_d;
                rd1_e_r        <= rd1_d;
                rd2_e_r        <= rd2_d;
            end
        end
    end

    // MEM forwarding value: forward PC+4 for JAL/JALR, else ALUResultM
    reg [1:0]  result_src_m_r;
    reg [31:0] alu_result_m_r, pc_plus4_m_r;
    wire [31:0] mem_fwd_data = (result_src_m_r == 2'b10) ? pc_plus4_m_r : alu_result_m_r;

    // Forwarding Muxes (AUIPC selects PC explicitly, immune to false forwarding)
    wire [31:0] rs1_fwd_e = (forward_a_e == 2'b10) ? mem_fwd_data :
                            (forward_a_e == 2'b01) ? result_w     : rd1_e_r;

    wire [31:0] src_a_e      = pc_as_srca_e_r ? pc_e_r : rs1_fwd_e;
    wire [31:0] write_data_e = (forward_b_e == 2'b10) ? mem_fwd_data :
                               (forward_b_e == 2'b01) ? result_w     : rd2_e_r;
    wire [31:0] src_b_e      = alu_src_e_r ? imm_ext_e_r : write_data_e;

    wire [31:0] alu_result_e;
    wire        branch_taken_e;

    alu u_alu (
        .src_a        (src_a_e),
        .src_b        (src_b_e),
        .alu_ctrl     (alu_ctrl_e_r),
        .funct3       (funct3_e_r),
        .branch_en    (branch_e_r),
        .alu_result   (alu_result_e),
        .branch_taken (branch_taken_e)
    );

    // Branch / JAL / JALR target (JALR uses forwarded rs1 and clears LSB per RV32I spec)
    wire [31:0] jalr_target_e = (rs1_fwd_e + imm_ext_e_r) & 32'hFFFF_FFFE;
    assign pc_target_e = jump_reg_e_r ? jalr_target_e : (pc_e_r + imm_ext_e_r);
    assign pc_src_e    = (branch_e_r && branch_taken_e) || jump_e_r;

    // =========================================================================
    // 4. EX/MEM Pipeline Register & MEM Stage (D-OBI Request)
    // =========================================================================
    reg        reg_write_m_r;
    reg [2:0]  funct3_m_r;
    reg [4:0]  rd_m_r;
    reg [31:0] write_data_m_r;

    assign rd_m        = rd_m_r;
    assign reg_write_m = reg_write_m_r;

    always @(posedge clk) begin
        if (!rst_n) begin
            reg_write_m_r  <= 1'b0;
            mem_read_m_r   <= 1'b0;
            mem_write_m_r  <= 1'b0;
            result_src_m_r <= 2'b00;
            funct3_m_r     <= 3'b000;
            rd_m_r         <= 5'd0;
            alu_result_m_r <= 32'd0;
            write_data_m_r <= 32'd0;
            pc_plus4_m_r   <= 32'd0;
        end else if (!global_stall) begin
            reg_write_m_r  <= reg_write_e_r;
            mem_read_m_r   <= mem_read_e_r;
            mem_write_m_r  <= mem_write_e_r;
            result_src_m_r <= result_src_e_r;
            funct3_m_r     <= funct3_e_r;
            rd_m_r         <= rd_e_r;
            alu_result_m_r <= alu_result_e;
            write_data_m_r <= write_data_e;
            pc_plus4_m_r   <= pc_plus4_e_r;
        end
    end

    // Store byte-enable & lane alignment
    reg [3:0]  d_be_comb;
    reg [31:0] d_wdata_comb;
    wire [1:0] byte_off_m = alu_result_m_r[1:0];

    always @(*) begin
        d_be_comb    = 4'b0000;
        d_wdata_comb = 32'd0;
        if (mem_write_m_r) begin
            case (funct3_m_r)
                3'b000: begin // SB
                    d_be_comb    = 4'b0001 << byte_off_m;
                    d_wdata_comb = {4{write_data_m_r[7:0]}};
                end
                3'b001: begin // SH
                    d_be_comb    = byte_off_m[1] ? 4'b1100 : 4'b0011;
                    d_wdata_comb = {2{write_data_m_r[15:0]}};
                end
                3'b010: begin // SW
                    d_be_comb    = 4'b1111;
                    d_wdata_comb = write_data_m_r;
                end
                default: begin
                    d_be_comb    = 4'b0000;
                    d_wdata_comb = 32'd0;
                end
            endcase
        end else if (mem_read_m_r) begin
            d_be_comb = 4'b1111;
        end
    end

    assign d_we    = mem_write_m_r;
    assign d_be    = d_be_comb;
    assign d_addr  = alu_result_m_r;
    assign d_wdata = d_wdata_comb;

    // Track D-OBI outstanding state & response skid buffer (when frozen by imem_wait)
    always @(posedge clk) begin
        if (!rst_n) begin
            d_outstanding <= 1'b0;
            d_req_sent_m  <= 1'b0;
            d_buf_valid   <= 1'b0;
            d_buf_rdata   <= 32'd0;
        end else begin
            if (d_req && d_gnt) begin
                d_outstanding <= 1'b1;
            end else if (d_rvalid) begin
                d_outstanding <= 1'b0;
            end

            // If MEM request was granted while imem_wait kept MEM frozen, avoid duplicate issue
            if (!global_stall) begin
                d_req_sent_m <= 1'b0;
            end else if (d_req && d_gnt) begin
                d_req_sent_m <= 1'b1;
            end

            // Capture arriving D-OBI rdata if WB is frozen by imem_wait
            if (d_rvalid && global_stall) begin
                d_buf_valid <= 1'b1;
                d_buf_rdata <= d_rdata;
            end else if (!global_stall) begin
                d_buf_valid <= 1'b0;
            end
        end
    end

    // =========================================================================
    // 5. MEM/WB Pipeline Register & WB Stage (Load Sign/Zero-Extend & Writeback)
    // =========================================================================
    reg        reg_write_w_r;
    reg [1:0]  result_src_w_r;
    reg [2:0]  funct3_w_r;
    reg [4:0]  rd_w_r;
    reg [31:0] alu_result_w_r, pc_plus4_w_r;

    assign rd_w        = rd_w_r;
    assign reg_write_w = reg_write_w_r;

    always @(posedge clk) begin
        if (!rst_n) begin
            reg_write_w_r  <= 1'b0;
            result_src_w_r <= 2'b00;
            funct3_w_r     <= 3'b000;
            rd_w_r         <= 5'd0;
            alu_result_w_r <= 32'd0;
            pc_plus4_w_r   <= 32'd0;
        end else if (!global_stall) begin
            reg_write_w_r  <= reg_write_m_r;
            result_src_w_r <= result_src_m_r;
            funct3_w_r     <= funct3_m_r;
            rd_w_r         <= rd_m_r;
            alu_result_w_r <= alu_result_m_r;
            pc_plus4_w_r   <= pc_plus4_m_r;
        end
    end

    wire [31:0] raw_load_w = d_buf_valid ? d_buf_rdata : d_rdata;
    wire [1:0]  byte_off_w = alu_result_w_r[1:0];

    reg [7:0]  load_byte_w;
    always @(*) begin
        case (byte_off_w)
            2'b00:   load_byte_w = raw_load_w[7:0];
            2'b01:   load_byte_w = raw_load_w[15:8];
            2'b10:   load_byte_w = raw_load_w[23:16];
            default: load_byte_w = raw_load_w[31:24];
        endcase
    end

    wire [15:0] load_half_w = byte_off_w[1] ? raw_load_w[31:16] : raw_load_w[15:0];

    reg [31:0] load_data_w;
    always @(*) begin
        case (funct3_w_r)
            3'b000:  load_data_w = {{24{load_byte_w[7]}},  load_byte_w}; // LB
            3'b001:  load_data_w = {{16{load_half_w[15]}}, load_half_w}; // LH
            3'b010:  load_data_w = raw_load_w;                           // LW
            3'b100:  load_data_w = {24'd0, load_byte_w};                 // LBU
            3'b101:  load_data_w = {16'd0, load_half_w};                 // LHU
            default: load_data_w = raw_load_w;
        endcase
    end

    assign result_w = (result_src_w_r == 2'b10) ? pc_plus4_w_r :
                      (result_src_w_r == 2'b01) ? load_data_w  :
                                                  alu_result_w_r;

endmodule
