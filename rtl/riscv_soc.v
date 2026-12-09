// RISC-V SoC Top-Level (Milestone 2: riscv_core + OBI SRAM + APB3 SiFive UART)
// M3 will insert l1_icache & l1_dcache on the I-OBI and Cacheable D-OBI paths.
module riscv_soc #(
    parameter integer IMEM_LATENCY = 1,
    parameter integer DMEM_LATENCY = 1
) (
    input  clk,
    input  rst_n,
    output uart_tx,
    input  uart_rx
);
    // Instruction OBI v1.2 bus
    wire        i_req, i_gnt, i_rvalid;
    wire [31:0] i_addr, i_rdata;

    // Data OBI v1.2 bus (Core -> Decoder)
    wire        d_req, d_gnt, d_we, d_rvalid;
    wire [3:0]  d_be;
    wire [31:0] d_addr, d_wdata, d_rdata;

    // Cacheable Data OBI bus (Decoder -> Main DMEM / future L1 D-Cache)
    wire        mem_d_req, mem_d_gnt, mem_d_we, mem_d_rvalid;
    wire [3:0]  mem_d_be;
    wire [31:0] mem_d_addr, mem_d_wdata, mem_d_rdata;

    // Uncacheable MMIO OBI bus (Decoder -> OBI-to-APB3 Bridge)
    wire        mmio_req, mmio_gnt, mmio_we, mmio_rvalid;
    wire [3:0]  mmio_be;
    wire [31:0] mmio_addr, mmio_wdata, mmio_rdata;

    // AMBA APB3 bus (Bridge -> SiFive UART)
    wire        psel, penable, pwrite, pready, pslverr;
    wire [31:0] paddr, pwdata, prdata;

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

    dmem_decoder u_dmem_decoder (
        .clk       (clk),
        .rst_n     (rst_n),
        .m_req     (d_req),
        .m_gnt     (d_gnt),
        .m_we      (d_we),
        .m_be      (d_be),
        .m_addr    (d_addr),
        .m_wdata   (d_wdata),
        .m_rvalid  (d_rvalid),
        .m_rdata   (d_rdata),
        .s0_req    (mem_d_req),
        .s0_gnt    (mem_d_gnt),
        .s0_we     (mem_d_we),
        .s0_be     (mem_d_be),
        .s0_addr   (mem_d_addr),
        .s0_wdata  (mem_d_wdata),
        .s0_rvalid (mem_d_rvalid),
        .s0_rdata  (mem_d_rdata),
        .s1_req    (mmio_req),
        .s1_gnt    (mmio_gnt),
        .s1_we     (mmio_we),
        .s1_be     (mmio_be),
        .s1_addr   (mmio_addr),
        .s1_wdata  (mmio_wdata),
        .s1_rvalid (mmio_rvalid),
        .s1_rdata  (mmio_rdata)
    );

    obi_sram #(
        .DEPTH_WORDS (1024),
        .ADDR_BITS   (10),
        .LATENCY     (DMEM_LATENCY)
    ) u_main_dmem (
        .clk    (clk),
        .rst_n  (rst_n),
        .req    (mem_d_req),
        .gnt    (mem_d_gnt),
        .we     (mem_d_we),
        .be     (mem_d_be),
        .addr   (mem_d_addr),
        .wdata  (mem_d_wdata),
        .rvalid (mem_d_rvalid),
        .rdata  (mem_d_rdata)
    );

    obi2apb_bridge u_obi2apb (
        .clk        (clk),
        .rst_n      (rst_n),
        .obi_req    (mmio_req),
        .obi_gnt    (mmio_gnt),
        .obi_we     (mmio_we),
        .obi_be     (mmio_be),
        .obi_addr   (mmio_addr),
        .obi_wdata  (mmio_wdata),
        .obi_rvalid (mmio_rvalid),
        .obi_rdata  (mmio_rdata),
        .psel       (psel),
        .penable    (penable),
        .pwrite     (pwrite),
        .paddr      (paddr),
        .pwdata     (pwdata),
        .prdata     (prdata),
        .pready     (pready),
        .pslverr    (pslverr)
    );

    uart_apb u_uart (
        .clk     (clk),
        .rst_n   (rst_n),
        .psel    (psel),
        .penable (penable),
        .pwrite  (pwrite),
        .paddr   (paddr),
        .pwdata  (pwdata),
        .prdata  (prdata),
        .pready  (pready),
        .pslverr (pslverr),
        .uart_tx (uart_tx),
        .uart_rx (uart_rx)
    );

endmodule
