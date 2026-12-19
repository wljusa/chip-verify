// System-level DUT: AXI4-Lite master port, APB bridge, GPIO/Timer/UART.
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
    output wire        irq_uart
);
    wire        psel_gpio, psel_timer, psel_uart;
    wire        penable, pwrite;
    wire [7:0]  paddr;
    wire [31:0] pwdata;
    wire [31:0] prdata_gpio, prdata_timer, prdata_uart;
    wire        pready_gpio, pready_timer, pready_uart;
    wire        pslverr_gpio, pslverr_timer, pslverr_uart;

    axil_to_apb u_bridge (
        .clk(clk),
        .rst_n(rst_n),
        .s_axi_awaddr(s_axi_awaddr),
        .s_axi_awvalid(s_axi_awvalid),
        .s_axi_awready(s_axi_awready),
        .s_axi_wdata(s_axi_wdata),
        .s_axi_wstrb(s_axi_wstrb),
        .s_axi_wvalid(s_axi_wvalid),
        .s_axi_wready(s_axi_wready),
        .s_axi_bresp(s_axi_bresp),
        .s_axi_bvalid(s_axi_bvalid),
        .s_axi_bready(s_axi_bready),
        .s_axi_araddr(s_axi_araddr),
        .s_axi_arvalid(s_axi_arvalid),
        .s_axi_arready(s_axi_arready),
        .s_axi_rdata(s_axi_rdata),
        .s_axi_rresp(s_axi_rresp),
        .s_axi_rvalid(s_axi_rvalid),
        .s_axi_rready(s_axi_rready),
        .psel_gpio(psel_gpio),
        .psel_timer(psel_timer),
        .psel_uart(psel_uart),
        .penable(penable),
        .pwrite(pwrite),
        .paddr(paddr),
        .pwdata(pwdata),
        .prdata_gpio(prdata_gpio),
        .prdata_timer(prdata_timer),
        .prdata_uart(prdata_uart),
        .pready_gpio(pready_gpio),
        .pready_timer(pready_timer),
        .pready_uart(pready_uart),
        .pslverr_gpio(pslverr_gpio),
        .pslverr_timer(pslverr_timer),
        .pslverr_uart(pslverr_uart)
    );

    apb_gpio u_gpio (
        .pclk(clk),
        .presetn(rst_n),
        .psel(psel_gpio),
        .penable(penable),
        .pwrite(pwrite),
        .paddr(paddr),
        .pwdata(pwdata),
        .prdata(prdata_gpio),
        .pready(pready_gpio),
        .pslverr(pslverr_gpio),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oe(gpio_oe),
        .irq(irq_gpio)
    );

    apb_timer u_timer (
        .pclk(clk),
        .presetn(rst_n),
        .psel(psel_timer),
        .penable(penable),
        .pwrite(pwrite),
        .paddr(paddr),
        .pwdata(pwdata),
        .prdata(prdata_timer),
        .pready(pready_timer),
        .pslverr(pslverr_timer),
        .irq(irq_timer)
    );

    apb_uart u_uart (
        .pclk(clk),
        .presetn(rst_n),
        .psel(psel_uart),
        .penable(penable),
        .pwrite(pwrite),
        .paddr(paddr),
        .pwdata(pwdata),
        .prdata(prdata_uart),
        .pready(pready_uart),
        .pslverr(pslverr_uart),
        .uart_rx(uart_rx),
        .uart_tx(uart_tx),
        .irq(irq_uart)
    );
endmodule
