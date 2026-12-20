// Unmapped AXI4-Lite slave. Completes every transfer with SLVERR.
`timescale 1ns/1ps

module axil_default_slave (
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
    input  wire        s_axi_rready
);
    localparam ST_IDLE  = 2'd0;
    localparam ST_BRESP = 2'd1;
    localparam ST_RRESP = 2'd2;

    reg [1:0] state;
    reg       aw_hs;
    reg       w_hs;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= ST_IDLE;
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;
            s_axi_bresp   <= 2'b10;
            s_axi_bvalid  <= 1'b0;
            s_axi_arready <= 1'b0;
            s_axi_rdata   <= 32'h0;
            s_axi_rresp   <= 2'b10;
            s_axi_rvalid  <= 1'b0;
            aw_hs         <= 1'b0;
            w_hs          <= 1'b0;
        end else begin
            case (state)
                ST_IDLE: begin
                    s_axi_bvalid  <= 1'b0;
                    s_axi_rvalid  <= 1'b0;
                    s_axi_awready <= !aw_hs;
                    s_axi_wready  <= !w_hs;
                    s_axi_arready <= 1'b1;
                    if (s_axi_awvalid && s_axi_awready)
                        aw_hs <= 1'b1;
                    if (s_axi_wvalid && s_axi_wready)
                        w_hs <= 1'b1;
                    if ((aw_hs || (s_axi_awvalid && s_axi_awready)) &&
                        (w_hs  || (s_axi_wvalid  && s_axi_wready))) begin
                        s_axi_awready <= 1'b0;
                        s_axi_wready  <= 1'b0;
                        s_axi_arready <= 1'b0;
                        s_axi_bresp   <= 2'b10;
                        s_axi_bvalid  <= 1'b1;
                        aw_hs         <= 1'b0;
                        w_hs          <= 1'b0;
                        state         <= ST_BRESP;
                    end else if (s_axi_arvalid && s_axi_arready) begin
                        s_axi_awready <= 1'b0;
                        s_axi_wready  <= 1'b0;
                        s_axi_arready <= 1'b0;
                        s_axi_rdata   <= 32'h0;
                        s_axi_rresp   <= 2'b10;
                        s_axi_rvalid  <= 1'b1;
                        state         <= ST_RRESP;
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
