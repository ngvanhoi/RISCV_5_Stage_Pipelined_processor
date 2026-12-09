// OBI v1.2 1-to-2 Address Decoder (Cacheable Data Space vs Uncacheable UART MMIO)
// - Uncacheable MMIO range: 0x1000_0000 - 0x1000_00FF (addr[31:8] == 24'h1000_00)
// - Single-outstanding: latches target select on req && gnt to mux response phase
module dmem_decoder (
    input         clk,
    input         rst_n,

    // Master port (from riscv_core D-OBI)
    input         m_req,
    output        m_gnt,
    input         m_we,
    input  [3:0]  m_be,
    input  [31:0] m_addr,
    input  [31:0] m_wdata,
    output        m_rvalid,
    output [31:0] m_rdata,

    // Slave 0: Cacheable Data Path (DMEM / L1 D-Cache)
    output        s0_req,
    input         s0_gnt,
    output        s0_we,
    output [3:0]  s0_be,
    output [31:0] s0_addr,
    output [31:0] s0_wdata,
    input         s0_rvalid,
    input  [31:0] s0_rdata,

    // Slave 1: Uncacheable MMIO Path (OBI-to-APB3 Bridge -> UART)
    output        s1_req,
    input         s1_gnt,
    output        s1_we,
    output [3:0]  s1_be,
    output [31:0] s1_addr,
    output [31:0] s1_wdata,
    input         s1_rvalid,
    input  [31:0] s1_rdata
);
    wire sel_mmio = (m_addr[31:8] == 24'h1000_00);
    reg  sel_mmio_q;

    // Request phase routing
    assign s0_req   = m_req && !sel_mmio;
    assign s0_we    = m_we;
    assign s0_be    = m_be;
    assign s0_addr  = m_addr;
    assign s0_wdata = m_wdata;

    assign s1_req   = m_req && sel_mmio;
    assign s1_we    = m_we;
    assign s1_be    = m_be;
    assign s1_addr  = m_addr;
    assign s1_wdata = m_wdata;

    assign m_gnt    = sel_mmio ? s1_gnt : s0_gnt;

    // Latch selected slave for response phase
    always @(posedge clk) begin
        if (!rst_n) begin
            sel_mmio_q <= 1'b0;
        end else if (m_req && m_gnt) begin
            sel_mmio_q <= sel_mmio;
        end
    end

    // Response phase mux
    assign m_rvalid = sel_mmio_q ? s1_rvalid : s0_rvalid;
    assign m_rdata  = sel_mmio_q ? s1_rdata  : s0_rdata;

endmodule
