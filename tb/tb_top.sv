`timescale 1ns/1ps

module tb_top;
  import uvm_pkg::*;
  import chip_verify_pkg::*;
  import ref_model_dpi::*;

  logic clk;
  logic rst_n;
  logic [7:0] gpio_in;
  logic [7:0] gpio_out;
  logic [7:0] gpio_oe;
  logic uart_rx;
  logic uart_tx;
  logic irq_gpio, irq_timer, irq_uart;

  initial begin
    clk = 0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 0;
    gpio_in = 8'h5A;
    uart_rx = 1;
    repeat (4) @(posedge clk);
    rst_n = 1;
  end

  apb_if  apb_vif (.pclk(clk), .presetn(rst_n));
  axil_if axil_vif (.clk(clk), .rst_n(rst_n));

  initial begin
    apb_vif.psel    = 1'b0;
    apb_vif.penable = 1'b0;
    apb_vif.pwrite  = 1'b0;
    apb_vif.paddr   = '0;
    apb_vif.pwdata  = '0;
    axil_vif.awvalid = 1'b0;
    axil_vif.wvalid  = 1'b0;
    axil_vif.bready  = 1'b0;
    axil_vif.arvalid = 1'b0;
    axil_vif.rready  = 1'b0;
    axil_vif.awaddr  = '0;
    axil_vif.wdata   = '0;
    axil_vif.wstrb   = 4'hF;
    axil_vif.araddr  = '0;
  end

`ifdef DUT_SOC
  soc_subsystem dut (
    .clk(clk),
    .rst_n(rst_n),
    .s_axi_awaddr(axil_vif.awaddr),
    .s_axi_awvalid(axil_vif.awvalid),
    .s_axi_awready(axil_vif.awready),
    .s_axi_wdata(axil_vif.wdata),
    .s_axi_wstrb(axil_vif.wstrb),
    .s_axi_wvalid(axil_vif.wvalid),
    .s_axi_wready(axil_vif.wready),
    .s_axi_bresp(axil_vif.bresp),
    .s_axi_bvalid(axil_vif.bvalid),
    .s_axi_bready(axil_vif.bready),
    .s_axi_araddr(axil_vif.araddr),
    .s_axi_arvalid(axil_vif.arvalid),
    .s_axi_arready(axil_vif.arready),
    .s_axi_rdata(axil_vif.rdata),
    .s_axi_rresp(axil_vif.rresp),
    .s_axi_rvalid(axil_vif.rvalid),
    .s_axi_rready(axil_vif.rready),
    .gpio_in(gpio_in),
    .gpio_out(gpio_out),
    .gpio_oe(gpio_oe),
    .uart_rx(uart_rx),
    .uart_tx(uart_tx),
    .irq_gpio(irq_gpio),
    .irq_timer(irq_timer),
    .irq_uart(irq_uart)
  );

  axil_sva u_axil_sva (
    .clk(clk),
    .rst_n(rst_n),
    .awaddr(axil_vif.awaddr),
    .awvalid(axil_vif.awvalid),
    .awready(axil_vif.awready),
    .wdata(axil_vif.wdata),
    .wvalid(axil_vif.wvalid),
    .wready(axil_vif.wready),
    .bvalid(axil_vif.bvalid),
    .bready(axil_vif.bready),
    .araddr(axil_vif.araddr),
    .arvalid(axil_vif.arvalid),
    .arready(axil_vif.arready),
    .rvalid(axil_vif.rvalid),
    .rready(axil_vif.rready)
  );
`else
  assign apb_vif.prdata  = prdata;
  assign apb_vif.pready  = pready;
  assign apb_vif.pslverr = pslverr;

  logic [31:0] prdata;
  logic        pready;
  logic        pslverr;

  `ifdef DUT_TIMER
    apb_timer dut (
      .pclk(clk), .presetn(rst_n),
      .psel(apb_vif.psel), .penable(apb_vif.penable), .pwrite(apb_vif.pwrite),
      .paddr(apb_vif.paddr), .pwdata(apb_vif.pwdata),
      .prdata(prdata), .pready(pready), .pslverr(pslverr),
      .irq(irq_timer)
    );
  `elsif DUT_UART
    apb_uart dut (
      .pclk(clk), .presetn(rst_n),
      .psel(apb_vif.psel), .penable(apb_vif.penable), .pwrite(apb_vif.pwrite),
      .paddr(apb_vif.paddr), .pwdata(apb_vif.pwdata),
      .prdata(prdata), .pready(pready), .pslverr(pslverr),
      .uart_rx(uart_rx), .uart_tx(uart_tx), .irq(irq_uart)
    );
  `else
    apb_gpio dut (
      .pclk(clk), .presetn(rst_n),
      .psel(apb_vif.psel), .penable(apb_vif.penable), .pwrite(apb_vif.pwrite),
      .paddr(apb_vif.paddr), .pwdata(apb_vif.pwdata),
      .prdata(prdata), .pready(pready), .pslverr(pslverr),
      .gpio_in(gpio_in), .gpio_out(gpio_out), .gpio_oe(gpio_oe), .irq(irq_gpio)
    );
  `endif

  apb_sva u_apb_sva (
    .pclk(clk),
    .presetn(rst_n),
    .psel(apb_vif.psel),
    .penable(apb_vif.penable),
    .pwrite(apb_vif.pwrite),
    .paddr(apb_vif.paddr),
    .pwdata(apb_vif.pwdata),
    .pready(apb_vif.pready)
  );
`endif

  initial begin
    chip_cfg cfg;
    cfg = chip_cfg::type_id::create("cfg");
    cfg.apb_vif  = apb_vif;
    cfg.axil_vif = axil_vif;
`ifdef DUT_SOC
    cfg.bus    = BUS_AXIL;
    cfg.periph = PERIPH_SOC;
`elsif DUT_TIMER
    cfg.bus    = BUS_APB;
    cfg.periph = PERIPH_TIMER;
`elsif DUT_UART
    cfg.bus    = BUS_APB;
    cfg.periph = PERIPH_UART;
`else
    cfg.bus    = BUS_APB;
    cfg.periph = PERIPH_GPIO;
`endif
    uvm_config_db#(chip_cfg)::set(null, "*", "cfg", cfg);
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_vif", apb_vif);
    uvm_config_db#(virtual axil_if)::set(null, "*", "axil_vif", axil_vif);
    ref_set_gpio_in(gpio_in);
    run_test();
  end
endmodule
