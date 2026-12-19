// Simplified APB UART with internal loopback and one wait state on TX writes.
`timescale 1ns/1ps

module apb_uart (
    input  wire        pclk,
    input  wire        presetn,
    input  wire        psel,
    input  wire        penable,
    input  wire        pwrite,
    input  wire [7:0]  paddr,
    input  wire [31:0] pwdata,
    output reg  [31:0] prdata,
    output reg         pready,
    output wire        pslverr,
    input  wire        uart_rx,
    output reg         uart_tx,
    output wire        irq
);
    localparam ADDR_TXDATA = 8'h00;
    localparam ADDR_RXDATA = 8'h04;
    localparam ADDR_STATUS = 8'h08;
    localparam ADDR_CTRL   = 8'h0C;

    reg        enable;
    reg        loopback;
    reg        tx_ready;
    reg        rx_valid;
    reg [7:0]  rxdata;
    reg [7:0]  tx_shift;
    reg [3:0]  tx_cnt;
    reg        tx_busy;
    reg        wait_done;

    wire apb_setup  = psel && !penable;
    wire apb_access = psel && penable;
    wire addr_ok    = (paddr == ADDR_TXDATA) || (paddr == ADDR_RXDATA) ||
                      (paddr == ADDR_STATUS) || (paddr == ADDR_CTRL);
    wire tx_write   = apb_access && pwrite && (paddr == ADDR_TXDATA) && addr_ok;

    assign irq     = rx_valid && enable;
    assign pslverr = apb_access && !addr_ok;

    always @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            enable    <= 1'b0;
            loopback  <= 1'b0;
            tx_ready  <= 1'b1;
            rx_valid  <= 1'b0;
            rxdata    <= 8'h00;
            tx_shift  <= 8'h00;
            tx_cnt    <= 4'h0;
            tx_busy   <= 1'b0;
            uart_tx   <= 1'b1;
            prdata    <= 32'h0;
            pready    <= 1'b1;
            wait_done <= 1'b0;
        end else begin
            if (tx_busy) begin
                if (tx_cnt == 4'd7) begin
                    tx_busy  <= 1'b0;
                    tx_ready <= 1'b1;
                    uart_tx  <= 1'b1;
                    if (loopback) begin
                        rxdata   <= tx_shift;
                        rx_valid <= 1'b1;
                    end
                end else begin
                    tx_cnt  <= tx_cnt + 4'd1;
                    uart_tx <= tx_shift[tx_cnt[2:0]];
                end
            end else if (!loopback && enable && uart_rx == 1'b0 && !rx_valid) begin
                rxdata   <= 8'hA5;
                rx_valid <= 1'b1;
            end

            if (apb_setup) begin
                wait_done <= 1'b0;
                pready    <= 1'b1;
            end

            if (tx_write && !wait_done) begin
                pready    <= 1'b0;
                wait_done <= 1'b1;
            end else if (apb_access) begin
                pready  <= 1'b1;
                if (pwrite && addr_ok) begin
                    case (paddr)
                        ADDR_TXDATA: begin
                            if (enable && tx_ready) begin
                                tx_shift <= pwdata[7:0];
                                tx_busy  <= 1'b1;
                                tx_ready <= 1'b0;
                                tx_cnt   <= 4'h0;
                                uart_tx  <= 1'b0;
                            end
                        end
                        ADDR_CTRL: begin
                            enable   <= pwdata[0];
                            loopback <= pwdata[1];
                        end
                        default: ;
                    endcase
                end
                if (!pwrite && (paddr == ADDR_RXDATA) && addr_ok)
                    rx_valid <= 1'b0;
            end

            if (apb_setup && !pwrite) begin
                case (paddr)
                    ADDR_TXDATA: prdata <= 32'h0;
                    ADDR_RXDATA: prdata <= {24'h0, rxdata};
                    ADDR_STATUS: prdata <= {30'h0, rx_valid, tx_ready};
                    ADDR_CTRL:   prdata <= {30'h0, loopback, enable};
                    default:     prdata <= 32'h0;
                endcase
            end
        end
    end
endmodule
