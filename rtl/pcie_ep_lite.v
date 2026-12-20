// Simplified PCIe endpoint: config space, TLP window, BAR memory. No LTSSM/PHY.
`timescale 1ns/1ps

module pcie_ep_lite (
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
    localparam ST_WRITE = 2'd1;
    localparam ST_BRESP = 2'd2;
    localparam ST_RRESP = 2'd3;

    localparam RESP_OKAY   = 2'b00;
    localparam RESP_SLVERR = 2'b10;

    reg [1:0]  state;
    reg [31:0] addr_q;
    reg [31:0] wdata_q;
    reg [3:0]  wstrb_q;
    reg        aw_hs;
    reg        w_hs;

    reg [31:0] cfg_cmd;
    reg [31:0] bar0;
    reg [31:0] tlp_ctrl;
    reg [31:0] tlp_addr;
    reg [31:0] tlp_data;
    reg [31:0] tlp_rdata;
    reg [31:0] tlp_status;
    reg [31:0] bar_mem [0:63];

    wire mse = cfg_cmd[1];
    integer i;

    function automatic [31:0] merge_strb;
        input [31:0] oldv;
        input [31:0] neuv;
        input [3:0]  strb;
        begin
            merge_strb = oldv;
            if (strb[0]) merge_strb[7:0]   = neuv[7:0];
            if (strb[1]) merge_strb[15:8]  = neuv[15:8];
            if (strb[2]) merge_strb[23:16] = neuv[23:16];
            if (strb[3]) merge_strb[31:24] = neuv[31:24];
        end
    endfunction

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
            addr_q        <= 32'h0;
            wdata_q       <= 32'h0;
            wstrb_q       <= 4'hF;
            aw_hs         <= 1'b0;
            w_hs          <= 1'b0;
            cfg_cmd       <= 32'h0;
            bar0          <= 32'h9000_0000;
            tlp_ctrl      <= 32'h0;
            tlp_addr      <= 32'h0;
            tlp_data      <= 32'h0;
            tlp_rdata     <= 32'h0;
            tlp_status    <= 32'h0;
            for (i = 0; i < 64; i = i + 1)
                bar_mem[i] <= 32'h0;
        end else begin
            case (state)
                ST_IDLE: begin
                    s_axi_bvalid  <= 1'b0;
                    s_axi_rvalid  <= 1'b0;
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
                        wstrb_q <= s_axi_wstrb;
                    end
                    if ((aw_hs || (s_axi_awvalid && s_axi_awready)) &&
                        (w_hs  || (s_axi_wvalid  && s_axi_wready))) begin
                        if (!aw_hs)
                            addr_q <= s_axi_awaddr;
                        if (!w_hs) begin
                            wdata_q <= s_axi_wdata;
                            wstrb_q <= s_axi_wstrb;
                        end
                        s_axi_awready <= 1'b0;
                        s_axi_wready  <= 1'b0;
                        s_axi_arready <= 1'b0;
                        aw_hs         <= 1'b0;
                        w_hs          <= 1'b0;
                        state         <= ST_WRITE;
                    end else if (s_axi_arvalid && s_axi_arready && !aw_hs && !w_hs) begin
                        s_axi_awready <= 1'b0;
                        s_axi_wready  <= 1'b0;
                        s_axi_arready <= 1'b0;
                        s_axi_rresp   <= RESP_OKAY;
                        if (s_axi_araddr[31:12] == 20'h00004) begin
                            case (s_axi_araddr[7:0])
`ifdef BUG_PCIE_BAD_ID
                                8'h00: s_axi_rdata <= 32'h5678_FFFF;
`else
                                8'h00: s_axi_rdata <= 32'h5678_1234;
`endif
                                8'h04: s_axi_rdata <= cfg_cmd;
                                8'h08: s_axi_rdata <= bar0;
                                default: begin
                                    s_axi_rdata <= 32'h0;
                                    s_axi_rresp <= RESP_SLVERR;
                                end
                            endcase
                        end else if (s_axi_araddr[31:12] == 20'h00005) begin
                            case (s_axi_araddr[7:0])
                                8'h00: s_axi_rdata <= tlp_ctrl;
                                8'h04: s_axi_rdata <= tlp_addr;
                                8'h08: s_axi_rdata <= tlp_data;
                                8'h0C: s_axi_rdata <= tlp_rdata;
                                8'h10: s_axi_rdata <= tlp_status;
                                default: begin
                                    s_axi_rdata <= 32'h0;
                                    s_axi_rresp <= RESP_SLVERR;
                                end
                            endcase
                        end else if ((s_axi_araddr[31:8] == bar0[31:8]) && mse) begin
                            s_axi_rdata <= bar_mem[s_axi_araddr[7:2]];
                        end else begin
                            s_axi_rdata <= 32'h0;
                            s_axi_rresp <= RESP_SLVERR;
                        end
                        s_axi_rvalid <= 1'b1;
                        state        <= ST_RRESP;
                    end
                end
                ST_WRITE: begin
                    s_axi_bresp <= RESP_OKAY;
                    if (addr_q[31:12] == 20'h00004) begin
                        if (addr_q[7:0] == 8'h04)
                            cfg_cmd <= {30'h0, wdata_q[1], 1'b0};
                        else if (addr_q[7:0] == 8'h08)
                            bar0 <= {wdata_q[31:8], 8'h00};
                        else
                            s_axi_bresp <= RESP_SLVERR;
                    end else if (addr_q[31:12] == 20'h00005) begin
                        if (addr_q[7:0] == 8'h04)
                            tlp_addr <= wdata_q;
                        else if (addr_q[7:0] == 8'h08)
                            tlp_data <= wdata_q;
                        else if (addr_q[7:0] == 8'h00) begin
                            tlp_ctrl   <= wdata_q;
                            tlp_status <= 32'h1;
                            tlp_rdata  <= 32'h0;
                            if (wdata_q[8]) begin
                                case (wdata_q[3:0])
                                    4'd0: begin
                                        case (tlp_addr[7:0])
`ifdef BUG_PCIE_BAD_ID
                                            8'h00: tlp_rdata <= 32'h5678_FFFF;
`else
                                            8'h00: tlp_rdata <= 32'h5678_1234;
`endif
                                            8'h04: tlp_rdata <= cfg_cmd;
                                            8'h08: tlp_rdata <= bar0;
                                            default: tlp_status <= 32'h3;
                                        endcase
                                    end
                                    4'd1: begin
                                        if (tlp_addr[7:0] == 8'h04)
                                            cfg_cmd <= {30'h0, tlp_data[1], 1'b0};
                                        else if (tlp_addr[7:0] == 8'h08)
                                            bar0 <= {tlp_data[31:8], 8'h00};
                                        else
                                            tlp_status <= 32'h3;
                                    end
                                    4'd2: begin
                                        if (!mse || tlp_addr[31:8] != 24'h0)
                                            tlp_status <= 32'h3;
                                        else
                                            tlp_rdata <= bar_mem[tlp_addr[7:2]];
                                    end
                                    4'd3: begin
                                        if (!mse || tlp_addr[31:8] != 24'h0)
                                            tlp_status <= 32'h3;
                                        else
                                            bar_mem[tlp_addr[7:2]] <= tlp_data;
                                    end
                                    default: tlp_status <= 32'h3;
                                endcase
                            end
                        end else
                            s_axi_bresp <= RESP_SLVERR;
                    end else if ((addr_q[31:8] == bar0[31:8]) && mse) begin
                        bar_mem[addr_q[7:2]] <= merge_strb(bar_mem[addr_q[7:2]], wdata_q, wstrb_q);
                    end else
                        s_axi_bresp <= RESP_SLVERR;
                    s_axi_bvalid <= 1'b1;
                    state        <= ST_BRESP;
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
