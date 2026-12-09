// RISC-V SoC Top-Level (Milestone 1: riscv_core <-> OBI SRAM)
// M2 will insert dmem_decoder + obi2apb_bridge + uart_apb; M3 will insert L1 I/D-Cache.
module riscv_soc #(
    parameter integer IMEM_LATENCY = 1,
    parameter integer DMEM_LATENCY = 1
) (
    input  clk,
    input  rst_n,
    output uart_tx,
    input  uart_rx
);
    // UART pins stubbed in M1 (connected in M2)
    assign uart_tx = 1'b1;
    /* verilator lint_off UNUSEDSIGNAL */
    wire unused_uart_rx = uart_rx;
    /* verilator lint_on UNUSEDSIGNAL */

    // Instruction OBI v1.2 bus
    wire        i_req, i_gnt, i_rvalid;
    wire [31:0] i_addr, i_rdata;

    // Data OBI v1.2 bus
    wire        d_req, d_gnt, d_we, d_rvalid;
    wire [3:0]  d_be;
    wire [31:0] d_addr, d_wdata, d_rdata;

    riscv_core u_core (
        .clk      (clk),
        .rst_n    (rst_n),
        .i_req    (i_req),
        .i_gnt    (i_gnt),
        .i_addr   (i_addr),
        .i_rvalid (i_rvalid),
        .i_rdata  (i_rdata),
        .d_req    (d_req),
        .d_gnt    (d_gnt),
        .d_we     (d_we),
        .d_be     (d_be),
        .d_addr   (d_addr),
        .d_wdata  (d_wdata),
        .d_rvalid (d_rvalid),
        .d_rdata  (d_rdata)
    );

    obi_sram #(
        .DEPTH_WORDS (1024),
        .ADDR_BITS   (10),
        .LATENCY     (IMEM_LATENCY)
    ) u_main_imem (
        .clk    (clk),
        .rst_n  (rst_n),
        .req    (i_req),
        .gnt    (i_gnt),
        .we     (1'b0),
        .be     (4'b1111),
        .addr   (i_addr),
        .wdata  (32'd0),
        .rvalid (i_rvalid),
        .rdata  (i_rdata)
    );

    obi_sram #(
        .DEPTH_WORDS (1024),
        .ADDR_BITS   (10),
        .LATENCY     (DMEM_LATENCY)
    ) u_main_dmem (
        .clk    (clk),
        .rst_n  (rst_n),
        .req    (d_req),
        .gnt    (d_gnt),
        .we     (d_we),
        .be     (d_be),
        .addr   (d_addr),
        .wdata  (d_wdata),
        .rvalid (d_rvalid),
        .rdata  (d_rdata)
    );

endmodule
