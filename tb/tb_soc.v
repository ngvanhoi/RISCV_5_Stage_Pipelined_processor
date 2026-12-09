`timescale 1ns/1ps

// Self-Checking SoC Testbench with OBI v1.2 + AMBA APB3 Assertions & UART Loopback
module tb_soc;
    parameter integer IMEM_LATENCY = 1;
    parameter integer DMEM_LATENCY = 1;
    parameter integer MAX_CYCLES   = 40000;

    reg  clk;
    reg  rst_n;
    wire uart_tx;
    wire uart_rx = uart_tx; // External RS-232 loopback for full-duplex TX/RX verification

    riscv_soc #(
        .IMEM_LATENCY (IMEM_LATENCY),
        .DMEM_LATENCY (DMEM_LATENCY)
    ) u_dut (
        .clk     (clk),
        .rst_n   (rst_n),
        .uart_tx (uart_tx),
        .uart_rx (uart_rx)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // -------------------------------------------------------------------------
    // 1. OBI v1.2 & AMBA APB3 Protocol Compliance Assertions
    // -------------------------------------------------------------------------
    reg        prev_i_req_stall;
    reg [31:0] prev_i_addr;
    reg        prev_d_req_stall;
    reg        prev_d_we;
    reg [3:0]  prev_d_be;
    reg [31:0] prev_d_addr;
    reg [31:0] prev_d_wdata;
    reg        prev_psel;
    reg        prev_penable;
    integer    i_out_cnt, d_out_cnt;

    always @(posedge clk) begin
        if (!rst_n) begin
            prev_i_req_stall <= 1'b0;
            prev_d_req_stall <= 1'b0;
            prev_psel        <= 1'b0;
            prev_penable     <= 1'b0;
            i_out_cnt        <= 0;
            d_out_cnt        <= 0;
        end else begin
            // OBI stability rule
            if (prev_i_req_stall && (!u_dut.i_req || (u_dut.i_addr !== prev_i_addr))) begin
                $display("[FAIL] I-OBI violation: req/addr changed while !gnt");
                $fatal(1);
            end
            prev_i_req_stall <= u_dut.i_req && !u_dut.i_gnt;
            prev_i_addr      <= u_dut.i_addr;

            if (prev_d_req_stall && (!u_dut.d_req || (u_dut.d_addr !== prev_d_addr) ||
                (u_dut.d_we !== prev_d_we) || (u_dut.d_be !== prev_d_be) ||
                (u_dut.d_we && (u_dut.d_wdata !== prev_d_wdata)))) begin
                $display("[FAIL] D-OBI violation: request changed while !gnt");
                $fatal(1);
            end
            prev_d_req_stall <= u_dut.d_req && !u_dut.d_gnt;
            prev_d_addr      <= u_dut.d_addr;
            prev_d_we        <= u_dut.d_we;
            prev_d_be        <= u_dut.d_be;
            prev_d_wdata     <= u_dut.d_wdata;

            // OBI single-outstanding response tracking
            if (u_dut.i_rvalid && (i_out_cnt == 0)) begin
                $display("[FAIL] I-OBI violation: unexpected i_rvalid");
                $fatal(1);
            end
            if (u_dut.d_rvalid && (d_out_cnt == 0)) begin
                $display("[FAIL] D-OBI violation: unexpected d_rvalid");
                $fatal(1);
            end
            i_out_cnt <= i_out_cnt + (u_dut.i_req && u_dut.i_gnt ? 1 : 0) - (u_dut.i_rvalid ? 1 : 0);
            d_out_cnt <= d_out_cnt + (u_dut.d_req && u_dut.d_gnt ? 1 : 0) - (u_dut.d_rvalid ? 1 : 0);

            // AMBA APB3 protocol assertions:
            // (a) penable must never be 1 without psel
            if (u_dut.penable && !u_dut.psel) begin
                $display("[FAIL] APB3 violation: penable=1 while psel=0");
                $fatal(1);
            end
            // (b) Setup phase (psel=1, penable=0) must transition to Access phase (psel=1, penable=1)
            if (prev_psel && !prev_penable && !(u_dut.psel && u_dut.penable)) begin
                $display("[FAIL] APB3 violation: SETUP did not transition to ACCESS");
                $fatal(1);
            end
            prev_psel    <= u_dut.psel;
            prev_penable <= u_dut.penable;
        end
    end

    // -------------------------------------------------------------------------
    // 2. Test Runner: Load +HEX_FILE, monitor DMEM[0x03FC] signature
    // -------------------------------------------------------------------------
    reg [1023:0] hex_file;
    integer      i, cyc;
    wire [31:0]  sig_word = u_dut.u_main_dmem.mem[10'h0FF]; // byte addr 0x03FC

    initial begin
        rst_n = 1'b0;

        for (i = 0; i < 1024; i = i + 1) begin
            u_dut.u_main_imem.mem[i] = 32'h0000_0013; // NOP
            u_dut.u_main_dmem.mem[i] = 32'h0000_0000;
        end

        if (!$value$plusargs("HEX_FILE=%s", hex_file)) begin
            $display("[FAIL] Missing +HEX_FILE=<path>");
            $fatal(1);
        end
        $readmemh(hex_file, u_dut.u_main_imem.mem);

        repeat (4) @(posedge clk);
        rst_n = 1'b1;

        for (cyc = 0; cyc < MAX_CYCLES; cyc = cyc + 1) begin
            @(posedge clk);
            if (sig_word == 32'hCAFE_BABE) begin
                $display("[PASS] %0s | LAT=(%0d,%0d) | cycles=%0d | OBI+APB3 assertions OK",
                         hex_file, IMEM_LATENCY, DMEM_LATENCY, cyc);
                $finish;
            end else if (sig_word[31:16] == 16'hDEAD) begin
                $display("[FAIL] %0s | LAT=(%0d,%0d) | failed at test_id=%0d (sig=0x%08x) cyc=%0d",
                         hex_file, IMEM_LATENCY, DMEM_LATENCY, sig_word[15:0], sig_word, cyc);
                $fatal(1);
            end
        end

        $display("[FAIL] %0s | LAT=(%0d,%0d) | TIMEOUT after %0d cycles (sig=0x%08x)",
                 hex_file, IMEM_LATENCY, DMEM_LATENCY, MAX_CYCLES, sig_word);
        $fatal(1);
    end

endmodule
