// AXI4-Lite interconnect: one master, four slaves plus default SLVERR.
`timescale 1ns/1ps

module axil_xbar (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] m_awaddr,
    input  wire        m_awvalid,
    output wire        m_awready,
    input  wire [31:0] m_wdata,
    input  wire [3:0]  m_wstrb,
    input  wire        m_wvalid,
    output wire        m_wready,
    output wire [1:0]  m_bresp,
    output wire        m_bvalid,
    input  wire        m_bready,
    input  wire [31:0] m_araddr,
    input  wire        m_arvalid,
    output wire        m_arready,
    output wire [31:0] m_rdata,
    output wire [1:0]  m_rresp,
    output wire        m_rvalid,
    input  wire        m_rready,
    output wire [31:0] s0_awaddr, s1_awaddr, s2_awaddr, s3_awaddr,
    output wire        s0_awvalid, s1_awvalid, s2_awvalid, s3_awvalid,
    input  wire        s0_awready, s1_awready, s2_awready, s3_awready,
    output wire [31:0] s0_wdata, s1_wdata, s2_wdata, s3_wdata,
    output wire [3:0]  s0_wstrb, s1_wstrb, s2_wstrb, s3_wstrb,
    output wire        s0_wvalid, s1_wvalid, s2_wvalid, s3_wvalid,
    input  wire        s0_wready, s1_wready, s2_wready, s3_wready,
    input  wire [1:0]  s0_bresp, s1_bresp, s2_bresp, s3_bresp,
    input  wire        s0_bvalid, s1_bvalid, s2_bvalid, s3_bvalid,
    output wire        s0_bready, s1_bready, s2_bready, s3_bready,
    output wire [31:0] s0_araddr, s1_araddr, s2_araddr, s3_araddr,
    output wire        s0_arvalid, s1_arvalid, s2_arvalid, s3_arvalid,
    input  wire        s0_arready, s1_arready, s2_arready, s3_arready,
    input  wire [31:0] s0_rdata, s1_rdata, s2_rdata, s3_rdata,
    input  wire [1:0]  s0_rresp, s1_rresp, s2_rresp, s3_rresp,
    input  wire        s0_rvalid, s1_rvalid, s2_rvalid, s3_rvalid,
    output wire        s0_rready, s1_rready, s2_rready, s3_rready
);
    function automatic [1:0] decode;
        input [31:0] addr;
        begin
            if (addr[31:16] == 16'h0000 && addr[15:12] <= 4'h2)
                decode = 2'd0;
            else if ((addr[31:12] == 20'h00003) || (addr[31:28] == 4'h8))
                decode = 2'd1;
            else if ((addr[31:12] == 20'h00004) || (addr[31:12] == 20'h00005) ||
                     (addr[31:28] == 4'h9))
                decode = 2'd2;
            else
                decode = 2'd3;
        end
    endfunction

    reg [1:0] wsel;
    reg [1:0] rsel;
    reg       wbusy;
    reg       rbusy;

    wire [1:0] wdec = decode(m_awaddr);
    wire [1:0] rdec = decode(m_araddr);
    wire [1:0] wcur = wbusy ? wsel : wdec;
    wire [1:0] rcur = rbusy ? rsel : rdec;
    // Do not forward W until AW is present or the write address has already been accepted.
    wire       wsel_valid = wbusy || m_awvalid;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wsel  <= 2'd0;
            rsel  <= 2'd0;
            wbusy <= 1'b0;
            rbusy <= 1'b0;
        end else begin
            if (!wbusy && m_awvalid && m_awready) begin
                wsel  <= wdec;
                wbusy <= 1'b1;
            end else if (wbusy && m_bvalid && m_bready) begin
                wbusy <= 1'b0;
            end
            if (!rbusy && m_arvalid && m_arready) begin
                rsel  <= rdec;
                rbusy <= 1'b1;
            end else if (rbusy && m_rvalid && m_rready) begin
                rbusy <= 1'b0;
            end
        end
    end

    assign s0_awaddr  = m_awaddr;
    assign s1_awaddr  = m_awaddr;
    assign s2_awaddr  = m_awaddr;
    assign s3_awaddr  = m_awaddr;
    assign s0_wdata   = m_wdata;
    assign s1_wdata   = m_wdata;
    assign s2_wdata   = m_wdata;
    assign s3_wdata   = m_wdata;
    assign s0_wstrb   = m_wstrb;
    assign s1_wstrb   = m_wstrb;
    assign s2_wstrb   = m_wstrb;
    assign s3_wstrb   = m_wstrb;
    assign s0_araddr  = m_araddr;
    assign s1_araddr  = m_araddr;
    assign s2_araddr  = m_araddr;
    assign s3_araddr  = m_araddr;

    assign s0_awvalid = m_awvalid && (wcur == 2'd0);
    assign s1_awvalid = m_awvalid && (wcur == 2'd1);
    assign s2_awvalid = m_awvalid && (wcur == 2'd2);
    assign s3_awvalid = m_awvalid && (wcur == 2'd3);
    assign s0_wvalid  = m_wvalid  && wsel_valid && (wcur == 2'd0);
    assign s1_wvalid  = m_wvalid  && wsel_valid && (wcur == 2'd1);
    assign s2_wvalid  = m_wvalid  && wsel_valid && (wcur == 2'd2);
    assign s3_wvalid  = m_wvalid  && wsel_valid && (wcur == 2'd3);
    assign s0_arvalid = m_arvalid && (rcur == 2'd0);
    assign s1_arvalid = m_arvalid && (rcur == 2'd1);
    assign s2_arvalid = m_arvalid && (rcur == 2'd2);
    assign s3_arvalid = m_arvalid && (rcur == 2'd3);

    assign m_awready = (wcur == 2'd0) ? s0_awready :
                       (wcur == 2'd1) ? s1_awready :
                       (wcur == 2'd2) ? s2_awready : s3_awready;
    assign m_wready  = !wsel_valid ? 1'b0 :
                       (wcur == 2'd0) ? s0_wready :
                       (wcur == 2'd1) ? s1_wready :
                       (wcur == 2'd2) ? s2_wready : s3_wready;
    assign m_arready = (rcur == 2'd0) ? s0_arready :
                       (rcur == 2'd1) ? s1_arready :
                       (rcur == 2'd2) ? s2_arready : s3_arready;

    assign m_bvalid = (wcur == 2'd0) ? s0_bvalid :
                      (wcur == 2'd1) ? s1_bvalid :
                      (wcur == 2'd2) ? s2_bvalid : s3_bvalid;
    assign m_bresp  = (wcur == 2'd0) ? s0_bresp :
                      (wcur == 2'd1) ? s1_bresp :
                      (wcur == 2'd2) ? s2_bresp : s3_bresp;
    assign m_rvalid = (rcur == 2'd0) ? s0_rvalid :
                      (rcur == 2'd1) ? s1_rvalid :
                      (rcur == 2'd2) ? s2_rvalid : s3_rvalid;
    assign m_rresp  = (rcur == 2'd0) ? s0_rresp :
                      (rcur == 2'd1) ? s1_rresp :
                      (rcur == 2'd2) ? s2_rresp : s3_rresp;
    assign m_rdata  = (rcur == 2'd0) ? s0_rdata :
                      (rcur == 2'd1) ? s1_rdata :
                      (rcur == 2'd2) ? s2_rdata : s3_rdata;

    assign s0_bready = m_bready && (wcur == 2'd0);
    assign s1_bready = m_bready && (wcur == 2'd1);
    assign s2_bready = m_bready && (wcur == 2'd2);
    assign s3_bready = m_bready && (wcur == 2'd3);
    assign s0_rready = m_rready && (rcur == 2'd0);
    assign s1_rready = m_rready && (rcur == 2'd1);
    assign s2_rready = m_rready && (rcur == 2'd2);
    assign s3_rready = m_rready && (rcur == 2'd3);
endmodule
