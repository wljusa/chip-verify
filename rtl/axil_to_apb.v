// AXI4-Lite to APB bridge. addr[15:12] selects the APB slave.
`timescale 1ns/1ps

module axil_to_apb (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output reg         s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output reg         s_axi_wready,
    output reg  [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [31:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output reg         s_axi_arready,
    output reg  [31:0] s_axi_rdata,
    output reg  [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,
    output reg         psel_gpio,
    output reg         psel_timer,
    output reg         psel_uart,
    output reg         penable,
    output reg         pwrite,
    output reg  [7:0]  paddr,
    output reg  [31:0] pwdata,
    input  wire [31:0] prdata_gpio,
    input  wire [31:0] prdata_timer,
    input  wire [31:0] prdata_uart,
    input  wire        pready_gpio,
    input  wire        pready_timer,
    input  wire        pready_uart,
    input  wire        pslverr_gpio,
    input  wire        pslverr_timer,
    input  wire        pslverr_uart
);
    localparam ST_IDLE   = 3'd0;
    localparam ST_SETUP  = 3'd1;
    localparam ST_ACCESS = 3'd2;
    localparam ST_BRESP  = 3'd3;
    localparam ST_RRESP  = 3'd4;

    localparam RESP_OKAY   = 2'b00;
    localparam RESP_SLVERR = 2'b10;

    reg [2:0]  state;
    reg [31:0] addr_q;
    reg [31:0] wdata_q;
    reg        write_q;
    reg        aw_hs;
    reg        w_hs;
    reg [7:0]  timeout;

    wire [3:0] sel = addr_q[15:12];
    wire       mapped = (sel == 4'h0) || (sel == 4'h1) || (sel == 4'h2);
    wire       pready = psel_gpio ? pready_gpio :
                        psel_timer ? pready_timer :
                        psel_uart ? pready_uart : 1'b1;
    wire       pslverr = psel_gpio ? pslverr_gpio :
                         psel_timer ? pslverr_timer :
                         psel_uart ? pslverr_uart : 1'b0;
    wire [31:0] prdata = psel_gpio ? prdata_gpio :
                         psel_timer ? prdata_timer :
                         psel_uart ? prdata_uart : 32'h0;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= ST_IDLE;
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;
            s_axi_bresp   <= RESP_OKAY;
            s_axi_bvalid  <= 1'b0;
            s_axi_arready <= 1'b0;
            s_axi_rdata   <= 32'h0;
            s_axi_rresp   <= RESP_OKAY;
            s_axi_rvalid  <= 1'b0;
            psel_gpio     <= 1'b0;
            psel_timer    <= 1'b0;
            psel_uart     <= 1'b0;
            penable       <= 1'b0;
            pwrite        <= 1'b0;
            paddr         <= 8'h0;
            pwdata        <= 32'h0;
            addr_q        <= 32'h0;
            wdata_q       <= 32'h0;
            write_q       <= 1'b0;
            aw_hs         <= 1'b0;
            w_hs          <= 1'b0;
            timeout       <= 8'h0;
        end else begin
            case (state)
                ST_IDLE: begin
                    s_axi_bvalid  <= 1'b0;
                    s_axi_rvalid  <= 1'b0;
                    psel_gpio     <= 1'b0;
                    psel_timer    <= 1'b0;
                    psel_uart     <= 1'b0;
                    penable       <= 1'b0;
                    timeout       <= 8'h0;
                    s_axi_awready <= !aw_hs;
                    s_axi_wready  <= !w_hs;
                    s_axi_arready <= !(aw_hs || w_hs);
                    if (s_axi_awvalid && s_axi_awready) begin
                        aw_hs  <= 1'b1;
                        addr_q <= s_axi_awaddr;
                    end
                    if (s_axi_wvalid && s_axi_wready) begin
                        w_hs    <= 1'b1;
                        wdata_q <= s_axi_wdata;
                    end
                    if ((aw_hs || (s_axi_awvalid && s_axi_awready)) &&
                        (w_hs  || (s_axi_wvalid  && s_axi_wready))) begin
                        if (!aw_hs)
                            addr_q <= s_axi_awaddr;
                        if (!w_hs)
                            wdata_q <= s_axi_wdata;
                        s_axi_awready <= 1'b0;
                        s_axi_wready  <= 1'b0;
                        s_axi_arready <= 1'b0;
                        write_q       <= 1'b1;
                        aw_hs         <= 1'b0;
                        w_hs          <= 1'b0;
                        state         <= ST_SETUP;
                    end else if (s_axi_arvalid && s_axi_arready && !aw_hs && !w_hs) begin
                        s_axi_arready <= 1'b0;
                        s_axi_awready <= 1'b0;
                        s_axi_wready  <= 1'b0;
                        addr_q        <= s_axi_araddr;
                        write_q       <= 1'b0;
                        state         <= ST_SETUP;
                    end
                end
                ST_SETUP: begin
                    s_axi_awready <= 1'b0;
                    s_axi_wready  <= 1'b0;
                    s_axi_arready <= 1'b0;
                    paddr         <= addr_q[7:0];
                    pwdata        <= wdata_q;
                    pwrite        <= write_q;
                    if (!mapped) begin
`ifdef BUG_BRIDGE_NO_SLVERR
                        if (write_q) begin
                            s_axi_bresp  <= RESP_OKAY;
                            s_axi_bvalid <= 1'b1;
                            state        <= ST_BRESP;
                        end else begin
                            s_axi_rdata  <= 32'h0;
                            s_axi_rresp  <= RESP_OKAY;
                            s_axi_rvalid <= 1'b1;
                            state        <= ST_RRESP;
                        end
`else
                        if (write_q) begin
                            s_axi_bresp  <= RESP_SLVERR;
                            s_axi_bvalid <= 1'b1;
                            state        <= ST_BRESP;
                        end else begin
                            s_axi_rdata  <= 32'h0;
                            s_axi_rresp  <= RESP_SLVERR;
                            s_axi_rvalid <= 1'b1;
                            state        <= ST_RRESP;
                        end
`endif
                    end else begin
                        psel_gpio  <= (sel == 4'h0);
                        psel_timer <= (sel == 4'h1);
                        psel_uart  <= (sel == 4'h2);
                        penable    <= 1'b0;
                        state      <= ST_ACCESS;
                    end
                end
                ST_ACCESS: begin
                    penable <= 1'b1;
                    timeout <= timeout + 8'h1;
                    if (penable && (pready || timeout == 8'hFF)) begin
                        psel_gpio  <= 1'b0;
                        psel_timer <= 1'b0;
                        psel_uart  <= 1'b0;
                        penable    <= 1'b0;
                        if (write_q) begin
`ifdef BUG_BRIDGE_NO_SLVERR
                            s_axi_bresp  <= RESP_OKAY;
`else
                            s_axi_bresp  <= (pslverr || timeout == 8'hFF) ? RESP_SLVERR : RESP_OKAY;
`endif
                            s_axi_bvalid <= 1'b1;
                            state        <= ST_BRESP;
                        end else begin
                            s_axi_rdata  <= prdata;
`ifdef BUG_BRIDGE_NO_SLVERR
                            s_axi_rresp  <= RESP_OKAY;
`else
                            s_axi_rresp  <= (pslverr || timeout == 8'hFF) ? RESP_SLVERR : RESP_OKAY;
`endif
                            s_axi_rvalid <= 1'b1;
                            state        <= ST_RRESP;
                        end
                    end
                end
                ST_BRESP: begin
                    if (s_axi_bready) begin
                        s_axi_bvalid <= 1'b0;
                        state        <= ST_IDLE;
                    end
                end
                ST_RRESP: begin
                    if (s_axi_rready) begin
                        s_axi_rvalid <= 1'b0;
                        state        <= ST_IDLE;
                    end
                end
                default: state <= ST_IDLE;
            endcase
        end
    end
endmodule
