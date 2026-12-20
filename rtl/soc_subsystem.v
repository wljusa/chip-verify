// System-level DUT: AXI4-Lite interconnect, APB bridge, DDR lite, PCIe lite.
`timescale 1ns/1ps

module soc_subsystem (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output wire        s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output wire        s_axi_wready,
    output wire [1:0]  s_axi_bresp,
    output wire        s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [31:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output wire        s_axi_arready,
    output wire [31:0] s_axi_rdata,
    output wire [1:0]  s_axi_rresp,
    output wire        s_axi_rvalid,
    input  wire        s_axi_rready,
    input  wire [7:0]  gpio_in,
    output wire [7:0]  gpio_out,
    output wire [7:0]  gpio_oe,
    input  wire        uart_rx,
    output wire        uart_tx,
    output wire        irq_gpio,
    output wire        irq_timer,
    output wire        irq_uart,
    output wire        psel_gpio,
    output wire        psel_timer,
    output wire        psel_uart,
    output wire        penable,
    output wire        pwrite,
    output wire [7:0]  paddr,
    output wire [31:0] pwdata,
    output wire [31:0] prdata_gpio,
    output wire [31:0] prdata_timer,
    output wire [31:0] prdata_uart,
    output wire        pready_gpio,
    output wire        pready_timer,
    output wire        pready_uart,
    output wire        pslverr_gpio,
    output wire        pslverr_timer,
    output wire        pslverr_uart,
    output wire        ddr_cmd_valid,
    output wire [2:0]  ddr_cmd,
    output wire [1:0]  ddr_cmd_bank,
    output wire [3:0]  ddr_cmd_row,
    output wire [3:0]  ddr_cmd_col
);
    wire [31:0] s0_awaddr, s1_awaddr, s2_awaddr, s3_awaddr;
    wire        s0_awvalid, s1_awvalid, s2_awvalid, s3_awvalid;
    wire        s0_awready, s1_awready, s2_awready, s3_awready;
    wire [31:0] s0_wdata, s1_wdata, s2_wdata, s3_wdata;
    wire [3:0]  s0_wstrb, s1_wstrb, s2_wstrb, s3_wstrb;
    wire        s0_wvalid, s1_wvalid, s2_wvalid, s3_wvalid;
    wire        s0_wready, s1_wready, s2_wready, s3_wready;
    wire [1:0]  s0_bresp, s1_bresp, s2_bresp, s3_bresp;
    wire        s0_bvalid, s1_bvalid, s2_bvalid, s3_bvalid;
    wire        s0_bready, s1_bready, s2_bready, s3_bready;
    wire [31:0] s0_araddr, s1_araddr, s2_araddr, s3_araddr;
    wire        s0_arvalid, s1_arvalid, s2_arvalid, s3_arvalid;
    wire        s0_arready, s1_arready, s2_arready, s3_arready;
    wire [31:0] s0_rdata, s1_rdata, s2_rdata, s3_rdata;
    wire [1:0]  s0_rresp, s1_rresp, s2_rresp, s3_rresp;
    wire        s0_rvalid, s1_rvalid, s2_rvalid, s3_rvalid;
    wire        s0_rready, s1_rready, s2_rready, s3_rready;

    axil_xbar u_xbar (
        .clk(clk), .rst_n(rst_n),
        .m_awaddr(s_axi_awaddr), .m_awvalid(s_axi_awvalid), .m_awready(s_axi_awready),
        .m_wdata(s_axi_wdata), .m_wstrb(s_axi_wstrb), .m_wvalid(s_axi_wvalid), .m_wready(s_axi_wready),
        .m_bresp(s_axi_bresp), .m_bvalid(s_axi_bvalid), .m_bready(s_axi_bready),
        .m_araddr(s_axi_araddr), .m_arvalid(s_axi_arvalid), .m_arready(s_axi_arready),
        .m_rdata(s_axi_rdata), .m_rresp(s_axi_rresp), .m_rvalid(s_axi_rvalid), .m_rready(s_axi_rready),
        .s0_awaddr(s0_awaddr), .s1_awaddr(s1_awaddr), .s2_awaddr(s2_awaddr), .s3_awaddr(s3_awaddr),
        .s0_awvalid(s0_awvalid), .s1_awvalid(s1_awvalid), .s2_awvalid(s2_awvalid), .s3_awvalid(s3_awvalid),
        .s0_awready(s0_awready), .s1_awready(s1_awready), .s2_awready(s2_awready), .s3_awready(s3_awready),
        .s0_wdata(s0_wdata), .s1_wdata(s1_wdata), .s2_wdata(s2_wdata), .s3_wdata(s3_wdata),
        .s0_wstrb(s0_wstrb), .s1_wstrb(s1_wstrb), .s2_wstrb(s2_wstrb), .s3_wstrb(s3_wstrb),
        .s0_wvalid(s0_wvalid), .s1_wvalid(s1_wvalid), .s2_wvalid(s2_wvalid), .s3_wvalid(s3_wvalid),
        .s0_wready(s0_wready), .s1_wready(s1_wready), .s2_wready(s2_wready), .s3_wready(s3_wready),
        .s0_bresp(s0_bresp), .s1_bresp(s1_bresp), .s2_bresp(s2_bresp), .s3_bresp(s3_bresp),
        .s0_bvalid(s0_bvalid), .s1_bvalid(s1_bvalid), .s2_bvalid(s2_bvalid), .s3_bvalid(s3_bvalid),
        .s0_bready(s0_bready), .s1_bready(s1_bready), .s2_bready(s2_bready), .s3_bready(s3_bready),
        .s0_araddr(s0_araddr), .s1_araddr(s1_araddr), .s2_araddr(s2_araddr), .s3_araddr(s3_araddr),
        .s0_arvalid(s0_arvalid), .s1_arvalid(s1_arvalid), .s2_arvalid(s2_arvalid), .s3_arvalid(s3_arvalid),
        .s0_arready(s0_arready), .s1_arready(s1_arready), .s2_arready(s2_arready), .s3_arready(s3_arready),
        .s0_rdata(s0_rdata), .s1_rdata(s1_rdata), .s2_rdata(s2_rdata), .s3_rdata(s3_rdata),
        .s0_rresp(s0_rresp), .s1_rresp(s1_rresp), .s2_rresp(s2_rresp), .s3_rresp(s3_rresp),
        .s0_rvalid(s0_rvalid), .s1_rvalid(s1_rvalid), .s2_rvalid(s2_rvalid), .s3_rvalid(s3_rvalid),
        .s0_rready(s0_rready), .s1_rready(s1_rready), .s2_rready(s2_rready), .s3_rready(s3_rready)
    );

    axil_to_apb u_bridge (
        .clk(clk), .rst_n(rst_n),
        .s_axi_awaddr(s0_awaddr), .s_axi_awvalid(s0_awvalid), .s_axi_awready(s0_awready),
        .s_axi_wdata(s0_wdata), .s_axi_wstrb(s0_wstrb), .s_axi_wvalid(s0_wvalid), .s_axi_wready(s0_wready),
        .s_axi_bresp(s0_bresp), .s_axi_bvalid(s0_bvalid), .s_axi_bready(s0_bready),
        .s_axi_araddr(s0_araddr), .s_axi_arvalid(s0_arvalid), .s_axi_arready(s0_arready),
        .s_axi_rdata(s0_rdata), .s_axi_rresp(s0_rresp), .s_axi_rvalid(s0_rvalid), .s_axi_rready(s0_rready),
        .psel_gpio(psel_gpio), .psel_timer(psel_timer), .psel_uart(psel_uart),
        .penable(penable), .pwrite(pwrite), .paddr(paddr), .pwdata(pwdata),
        .prdata_gpio(prdata_gpio), .prdata_timer(prdata_timer), .prdata_uart(prdata_uart),
        .pready_gpio(pready_gpio), .pready_timer(pready_timer), .pready_uart(pready_uart),
        .pslverr_gpio(pslverr_gpio), .pslverr_timer(pslverr_timer), .pslverr_uart(pslverr_uart)
    );

    ddr_lite u_ddr (
        .clk(clk), .rst_n(rst_n),
        .s_axi_awaddr(s1_awaddr), .s_axi_awvalid(s1_awvalid), .s_axi_awready(s1_awready),
        .s_axi_wdata(s1_wdata), .s_axi_wstrb(s1_wstrb), .s_axi_wvalid(s1_wvalid), .s_axi_wready(s1_wready),
        .s_axi_bresp(s1_bresp), .s_axi_bvalid(s1_bvalid), .s_axi_bready(s1_bready),
        .s_axi_araddr(s1_araddr), .s_axi_arvalid(s1_arvalid), .s_axi_arready(s1_arready),
        .s_axi_rdata(s1_rdata), .s_axi_rresp(s1_rresp), .s_axi_rvalid(s1_rvalid), .s_axi_rready(s1_rready),
        .cmd_valid(ddr_cmd_valid), .cmd(ddr_cmd), .cmd_bank(ddr_cmd_bank),
        .cmd_row(ddr_cmd_row), .cmd_col(ddr_cmd_col)
    );

    pcie_ep_lite u_pcie (
        .clk(clk), .rst_n(rst_n),
        .s_axi_awaddr(s2_awaddr), .s_axi_awvalid(s2_awvalid), .s_axi_awready(s2_awready),
        .s_axi_wdata(s2_wdata), .s_axi_wstrb(s2_wstrb), .s_axi_wvalid(s2_wvalid), .s_axi_wready(s2_wready),
        .s_axi_bresp(s2_bresp), .s_axi_bvalid(s2_bvalid), .s_axi_bready(s2_bready),
        .s_axi_araddr(s2_araddr), .s_axi_arvalid(s2_arvalid), .s_axi_arready(s2_arready),
        .s_axi_rdata(s2_rdata), .s_axi_rresp(s2_rresp), .s_axi_rvalid(s2_rvalid), .s_axi_rready(s2_rready)
    );

    axil_default_slave u_def (
        .clk(clk), .rst_n(rst_n),
        .s_axi_awaddr(s3_awaddr), .s_axi_awvalid(s3_awvalid), .s_axi_awready(s3_awready),
        .s_axi_wdata(s3_wdata), .s_axi_wstrb(s3_wstrb), .s_axi_wvalid(s3_wvalid), .s_axi_wready(s3_wready),
        .s_axi_bresp(s3_bresp), .s_axi_bvalid(s3_bvalid), .s_axi_bready(s3_bready),
        .s_axi_araddr(s3_araddr), .s_axi_arvalid(s3_arvalid), .s_axi_arready(s3_arready),
        .s_axi_rdata(s3_rdata), .s_axi_rresp(s3_rresp), .s_axi_rvalid(s3_rvalid), .s_axi_rready(s3_rready)
    );

    apb_gpio u_gpio (
        .pclk(clk), .presetn(rst_n),
        .psel(psel_gpio), .penable(penable), .pwrite(pwrite),
        .paddr(paddr), .pwdata(pwdata),
        .prdata(prdata_gpio), .pready(pready_gpio), .pslverr(pslverr_gpio),
        .gpio_in(gpio_in), .gpio_out(gpio_out), .gpio_oe(gpio_oe), .irq(irq_gpio)
    );

    apb_timer u_timer (
        .pclk(clk), .presetn(rst_n),
        .psel(psel_timer), .penable(penable), .pwrite(pwrite),
        .paddr(paddr), .pwdata(pwdata),
        .prdata(prdata_timer), .pready(pready_timer), .pslverr(pslverr_timer),
        .irq(irq_timer)
    );

    apb_uart u_uart (
        .pclk(clk), .presetn(rst_n),
        .psel(psel_uart), .penable(penable), .pwrite(pwrite),
        .paddr(paddr), .pwdata(pwdata),
        .prdata(prdata_uart), .pready(pready_uart), .pslverr(pslverr_uart),
        .uart_rx(uart_rx), .uart_tx(uart_tx), .irq(irq_uart)
    );
endmodule
