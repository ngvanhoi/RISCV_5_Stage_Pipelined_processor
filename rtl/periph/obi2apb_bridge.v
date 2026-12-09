// OBI v1.2 to AMBA APB3 Protocol Bridge (Single-Outstanding)
// FSM: IDLE -> SETUP (psel=1, penable=0) -> ACCESS (psel=1, penable=1) -> IDLE
module obi2apb_bridge (
    input         clk,
    input         rst_n,

    // OBI v1.2 Slave Interface
    input         obi_req,
    output        obi_gnt,
    input         obi_we,
    input  [3:0]  obi_be,
    input  [31:0] obi_addr,
    input  [31:0] obi_wdata,
    output reg        obi_rvalid,
    output reg [31:0] obi_rdata,

    // AMBA APB3 Master Interface
    output reg        psel,
    output reg        penable,
    output reg        pwrite,
    output reg [31:0] paddr,
    output reg [31:0] pwdata,
    input      [31:0] prdata,
    input             pready,
    input             pslverr
);
    localparam [1:0] ST_IDLE   = 2'd0;
    localparam [1:0] ST_SETUP  = 2'd1;
    localparam [1:0] ST_ACCESS = 2'd2;

    reg [1:0] state;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [3:0] unused_be      = obi_be;
    wire       unused_pslverr = pslverr;
    /* verilator lint_on UNUSEDSIGNAL */

    assign obi_gnt = (state == ST_IDLE);

    always @(posedge clk) begin
        if (!rst_n) begin
            state      <= ST_IDLE;
            psel       <= 1'b0;
            penable    <= 1'b0;
            pwrite     <= 1'b0;
            paddr      <= 32'd0;
            pwdata     <= 32'd0;
            obi_rvalid <= 1'b0;
            obi_rdata  <= 32'd0;
        end else begin
            obi_rvalid <= 1'b0;

            case (state)
                ST_IDLE: begin
                    psel    <= 1'b0;
                    penable <= 1'b0;
                    if (obi_req) begin
                        psel    <= 1'b1;
                        penable <= 1'b0;
                        pwrite  <= obi_we;
                        paddr   <= obi_addr;
                        pwdata  <= obi_wdata;
                        state   <= ST_SETUP;
                    end
                end

                ST_SETUP: begin
                    // Transition directly to ACCESS phase on next clock
                    psel    <= 1'b1;
                    penable <= 1'b1;
                    state   <= ST_ACCESS;
                end

                ST_ACCESS: begin
                    if (pready) begin
                        psel       <= 1'b0;
                        penable    <= 1'b0;
                        obi_rvalid <= 1'b1;
                        obi_rdata  <= prdata;
                        state      <= ST_IDLE;
                    end
                end

                default: begin
                    state   <= ST_IDLE;
                    psel    <= 1'b0;
                    penable <= 1'b0;
                end
            endcase
        end
    end

endmodule
