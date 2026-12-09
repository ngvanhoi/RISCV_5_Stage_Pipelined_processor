// Parameterized OBI v1.2 Synchronous SRAM (Single-Outstanding)
// - Supports LATENCY = 1 (zero-wait-state 1-cycle BRAM/SRAM) or LATENCY > 1 (backing memory)
// - Full byte-enable write masking (be[3:0])
module obi_sram #(
    parameter integer DEPTH_WORDS = 1024, // 4 KB default
    parameter integer ADDR_BITS   = 10,   // log2(DEPTH_WORDS)
    parameter integer LATENCY     = 1     // >= 1 cycles from req&&gnt to rvalid
) (
    input             clk,
    input             rst_n,
    input             req,
    output            gnt,
    input             we,
    input      [3:0]  be,
    input      [31:0] addr,
    input      [31:0] wdata,
    output reg        rvalid,
    output reg [31:0] rdata
);
    reg [31:0] mem [0:DEPTH_WORDS-1];

    wire [ADDR_BITS-1:0] word_addr = addr[ADDR_BITS+1:2];

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_addr_bits = addr;
    /* verilator lint_on UNUSEDSIGNAL */

    generate
        if (LATENCY <= 1) begin : g_lat1
            assign gnt = 1'b1;

            always @(posedge clk) begin
                if (!rst_n) begin
                    rvalid <= 1'b0;
                    rdata  <= 32'd0;
                end else begin
                    rvalid <= req;
                    if (req) begin
                        if (we) begin
                            if (be[0]) mem[word_addr][7:0]   <= wdata[7:0];
                            if (be[1]) mem[word_addr][15:8]  <= wdata[15:8];
                            if (be[2]) mem[word_addr][23:16] <= wdata[23:16];
                            if (be[3]) mem[word_addr][31:24] <= wdata[31:24];
                            rdata <= 32'd0;
                        end else begin
                            rdata <= mem[word_addr];
                        end
                    end
                end
            end
        end else begin : g_latn
            reg                  busy;
            reg [7:0]            cnt;
            reg                  we_q;
            reg [3:0]            be_q;
            reg [ADDR_BITS-1:0]  addr_q;
            reg [31:0]           wdata_q;

            assign gnt = !busy;

            always @(posedge clk) begin
                if (!rst_n) begin
                    busy    <= 1'b0;
                    cnt     <= 8'd0;
                    we_q    <= 1'b0;
                    be_q    <= 4'd0;
                    addr_q  <= {ADDR_BITS{1'b0}};
                    wdata_q <= 32'd0;
                    rvalid  <= 1'b0;
                    rdata   <= 32'd0;
                end else begin
                    rvalid <= 1'b0;
                    if (req && gnt) begin
                        busy    <= 1'b1;
                        cnt     <= LATENCY[7:0] - 8'd2;
                        we_q    <= we;
                        be_q    <= be;
                        addr_q  <= word_addr;
                        wdata_q <= wdata;
                    end else if (busy) begin
                        if (cnt == 8'd0) begin
                            busy   <= 1'b0;
                            rvalid <= 1'b1;
                            if (we_q) begin
                                if (be_q[0]) mem[addr_q][7:0]   <= wdata_q[7:0];
                                if (be_q[1]) mem[addr_q][15:8]  <= wdata_q[15:8];
                                if (be_q[2]) mem[addr_q][23:16] <= wdata_q[23:16];
                                if (be_q[3]) mem[addr_q][31:24] <= wdata_q[31:24];
                                rdata <= 32'd0;
                            end else begin
                                rdata <= mem[addr_q];
                            end
                        end else begin
                            cnt <= cnt - 8'd1;
                        end
                    end
                end
            end
        end
    endgenerate

endmodule
