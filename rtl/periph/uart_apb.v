// SiFive FE310-G002 Compatible UART Controller (AMBA APB3 Slave, Polling Subset)
// Register Map (Base 0x1000_0000):
//   0x00 txdata : [7:0] data (W), [31] full (R)
//   0x04 rxdata : [7:0] data (R), [31] empty (R)  [clear-on-read when empty==0]
//   0x08 txctrl : [0] txen (R/W), [1] nstop (R/W: 0=8N1, 1=8N2)
//   0x0C rxctrl : [0] rxen (R/W)
//   0x10 ie     : Reserved (0)
//   0x14 ip     : Reserved (0)
//   0x18 div    : [15:0] div (R/W, reset 16'd433 -> Baud = f_clk / (div + 1))
module uart_apb (
    input         clk,
    input         rst_n,

    // AMBA APB3 Slave Interface (0 wait-state)
    input         psel,
    input         penable,
    input         pwrite,
    input  [31:0] paddr,
    input  [31:0] pwdata,
    output reg [31:0] prdata,
    output        pready,
    output        pslverr,

    // External RS-232 Pins
    output reg    uart_tx,
    input         uart_rx
);
    assign pready  = 1'b1;
    assign pslverr = 1'b0;

    wire apb_access = psel && penable;
    wire apb_write  = apb_access && pwrite;
    wire apb_read   = apb_access && !pwrite;
    wire [7:0] reg_off = paddr[7:0];

    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0] unused_paddr  = paddr;
    wire [31:0] unused_pwdata = pwdata;
    /* verilator lint_on UNUSEDSIGNAL */

    // Control & Divisor Registers
    reg        txen;
    reg        nstop;
    reg        rxen;
    reg [15:0] baud_div;

    // =========================================================================
    // 1. TX FSM (8N1 / 8N2, LSB-first)
    // =========================================================================
    localparam [2:0] TX_IDLE  = 3'd0;
    localparam [2:0] TX_START = 3'd1;
    localparam [2:0] TX_DATA  = 3'd2;
    localparam [2:0] TX_STOP1 = 3'd3;
    localparam [2:0] TX_STOP2 = 3'd4;

    reg [2:0]  tx_state;
    reg [15:0] tx_cnt;
    reg [2:0]  tx_bit_idx;
    reg [7:0]  tx_shift;
    wire       tx_full = (tx_state != TX_IDLE);

    always @(posedge clk) begin
        if (!rst_n) begin
            tx_state   <= TX_IDLE;
            tx_cnt     <= 16'd0;
            tx_bit_idx <= 3'd0;
            tx_shift   <= 8'd0;
            uart_tx    <= 1'b1;
        end else begin
            case (tx_state)
                TX_IDLE: begin
                    uart_tx <= 1'b1;
                    if (apb_write && (reg_off == 8'h00) && txen) begin
                        tx_shift   <= pwdata[7:0];
                        tx_cnt     <= baud_div;
                        tx_bit_idx <= 3'd0;
                        uart_tx    <= 1'b0; // Start bit
                        tx_state   <= TX_START;
                    end
                end

                TX_START: begin
                    uart_tx <= 1'b0;
                    if (tx_cnt == 16'd0) begin
                        tx_cnt   <= baud_div;
                        uart_tx  <= tx_shift[0];
                        tx_state <= TX_DATA;
                    end else begin
                        tx_cnt <= tx_cnt - 16'd1;
                    end
                end

                TX_DATA: begin
                    uart_tx <= tx_shift[0];
                    if (tx_cnt == 16'd0) begin
                        tx_cnt <= baud_div;
                        if (tx_bit_idx == 3'd7) begin
                            uart_tx  <= 1'b1; // Stop bit 1
                            tx_state <= TX_STOP1;
                        end else begin
                            tx_shift   <= {1'b0, tx_shift[7:1]};
                            tx_bit_idx <= tx_bit_idx + 3'd1;
                            uart_tx    <= tx_shift[1];
                        end
                    end else begin
                        tx_cnt <= tx_cnt - 16'd1;
                    end
                end

                TX_STOP1: begin
                    uart_tx <= 1'b1;
                    if (tx_cnt == 16'd0) begin
                        if (nstop) begin
                            tx_cnt   <= baud_div;
                            tx_state <= TX_STOP2;
                        end else begin
                            tx_state <= TX_IDLE;
                        end
                    end else begin
                        tx_cnt <= tx_cnt - 16'd1;
                    end
                end

                TX_STOP2: begin
                    uart_tx <= 1'b1;
                    if (tx_cnt == 16'd0) begin
                        tx_state <= TX_IDLE;
                    end else begin
                        tx_cnt <= tx_cnt - 16'd1;
                    end
                end

                default: begin
                    tx_state <= TX_IDLE;
                    uart_tx  <= 1'b1;
                end
            endcase
        end
    end

    // =========================================================================
    // 2. RX Path: 2-FF Synchronizer + Mid-Bit Sampling FSM
    // =========================================================================
    reg rx_s1, rx_s2, rx_prev;
    always @(posedge clk) begin
        if (!rst_n) begin
            rx_s1   <= 1'b1;
            rx_s2   <= 1'b1;
            rx_prev <= 1'b1;
        end else begin
            rx_s1   <= uart_rx;
            rx_s2   <= rx_s1;
            rx_prev <= rx_s2;
        end
    end

    localparam [1:0] RX_IDLE  = 2'd0;
    localparam [1:0] RX_START = 2'd1;
    localparam [1:0] RX_DATA  = 2'd2;
    localparam [1:0] RX_STOP  = 2'd3;

    reg [1:0]  rx_state;
    reg [15:0] rx_cnt;
    reg [2:0]  rx_bit_idx;
    reg [7:0]  rx_shift;
    reg [7:0]  rx_data_reg;
    reg        rx_empty;

    wire rx_fall = rx_prev && !rx_s2;

    always @(posedge clk) begin
        if (!rst_n) begin
            rx_state    <= RX_IDLE;
            rx_cnt      <= 16'd0;
            rx_bit_idx  <= 3'd0;
            rx_shift    <= 8'd0;
            rx_data_reg <= 8'd0;
            rx_empty    <= 1'b1;
        end else begin
            // Clear-on-read of rxdata (0x04)
            if (apb_read && (reg_off == 8'h04) && !rx_empty) begin
                rx_empty <= 1'b1;
            end

            case (rx_state)
                RX_IDLE: begin
                    if (rxen && rx_fall) begin
                        rx_cnt   <= {1'b0, baud_div[15:1]}; // Half-bit delay to mid-bit
                        rx_state <= RX_START;
                    end
                end

                RX_START: begin
                    if (rx_cnt == 16'd0) begin
                        if (!rx_s2) begin
                            rx_cnt     <= baud_div;
                            rx_bit_idx <= 3'd0;
                            rx_state   <= RX_DATA;
                        end else begin
                            rx_state   <= RX_IDLE; // False glitch on RX
                        end
                    end else begin
                        rx_cnt <= rx_cnt - 16'd1;
                    end
                end

                RX_DATA: begin
                    if (rx_cnt == 16'd0) begin
                        rx_cnt   <= baud_div;
                        rx_shift <= {rx_s2, rx_shift[7:1]}; // LSB-first
                        if (rx_bit_idx == 3'd7) begin
                            rx_state <= RX_STOP;
                        end else begin
                            rx_bit_idx <= rx_bit_idx + 3'd1;
                        end
                    end else begin
                        rx_cnt <= rx_cnt - 16'd1;
                    end
                end

                RX_STOP: begin
                    if (rx_cnt == 16'd0) begin
                        if (rx_s2) begin // Valid stop bit
                            rx_data_reg <= rx_shift;
                            rx_empty    <= 1'b0;
                        end
                        rx_state <= RX_IDLE;
                    end else begin
                        rx_cnt <= rx_cnt - 16'd1;
                    end
                end

                default: rx_state <= RX_IDLE;
            endcase
        end
    end

    // =========================================================================
    // 3. APB3 Control Register Writes & Combinational Read Mux
    // =========================================================================
    always @(posedge clk) begin
        if (!rst_n) begin
            txen     <= 1'b0;
            nstop    <= 1'b0;
            rxen     <= 1'b0;
            baud_div <= 16'd433; // Default 50 MHz @ 115200 bps
        end else if (apb_write) begin
            case (reg_off)
                8'h08: begin
                    txen  <= pwdata[0];
                    nstop <= pwdata[1];
                end
                8'h0C: rxen     <= pwdata[0];
                8'h18: baud_div <= pwdata[15:0];
                default: ;
            endcase
        end
    end

    always @(*) begin
        case (reg_off)
            8'h00:   prdata = {tx_full, 31'd0};
            8'h04:   prdata = {rx_empty, 23'd0, rx_data_reg};
            8'h08:   prdata = {30'd0, nstop, txen};
            8'h0C:   prdata = {31'd0, rxen};
            8'h18:   prdata = {16'd0, baud_div};
            default: prdata = 32'd0;
        endcase
    end

endmodule
