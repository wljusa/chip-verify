`timescale 1ns/1ps

module tb_top;
  import uvm_pkg::*;
  import chip_verify_pkg::*;
  import ref_model_dpi::*;

  logic clk;
  logic rst_n;

  initial begin
    clk = 0;
    forever #5 clk = ~clk;
  end

  initial begin
    rst_n = 0;
    repeat (4) @(posedge clk);
    rst_n = 1;
  end

  apb_if  apb_vif (.pclk(clk), .presetn(rst_n));
  apb_if  apb_sys_vif (.pclk(clk), .presetn(rst_n));
  axil_if axil_vif (.clk(clk), .rst_n(rst_n));
  side_if side_vif (.clk(clk), .rst_n(rst_n));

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
    side_vif.gpio_in = 8'h5A;
    side_vif.uart_rx = 1'b1;
    side_vif.irq_gpio = 1'b0;
    side_vif.irq_timer = 1'b0;
    side_vif.irq_uart = 1'b0;
    side_vif.ddr_cmd_valid = 1'b0;
    side_vif.ddr_cmd = '0;
    side_vif.ddr_cmd_bank = '0;
  end

  always @(posedge clk) begin
    if (!rst_n) ref_reset();
    else ref_tick(side_vif.gpio_in, side_vif.uart_rx);
  end

`ifdef DUT_SOC
  wire [3:0]  soc_ddr_row, soc_ddr_col;

  assign apb_sys_vif.psel    = side_vif.apb_psel_gpio | side_vif.apb_psel_timer | side_vif.apb_psel_uart;
  assign apb_sys_vif.penable = side_vif.apb_penable;
  assign apb_sys_vif.pwrite  = side_vif.apb_pwrite;
  assign apb_sys_vif.paddr   = side_vif.apb_paddr;
  assign apb_sys_vif.pwdata  = side_vif.apb_pwdata;
  assign apb_sys_vif.prdata  = side_vif.apb_psel_gpio ? side_vif.apb_prdata_gpio :
                               side_vif.apb_psel_timer ? side_vif.apb_prdata_timer : side_vif.apb_prdata_uart;
  assign apb_sys_vif.pready  = side_vif.apb_psel_gpio ? side_vif.apb_pready_gpio :
                               side_vif.apb_psel_timer ? side_vif.apb_pready_timer : side_vif.apb_pready_uart;
  assign apb_sys_vif.pslverr = side_vif.apb_psel_gpio ? side_vif.apb_pslverr_gpio :
                               side_vif.apb_psel_timer ? side_vif.apb_pslverr_timer : side_vif.apb_pslverr_uart;
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) side_vif.apb_sel <= 2'd0;
    else if (side_vif.apb_psel_gpio)  side_vif.apb_sel <= 2'd0;
    else if (side_vif.apb_psel_timer) side_vif.apb_sel <= 2'd1;
    else if (side_vif.apb_psel_uart)  side_vif.apb_sel <= 2'd2;
  end

  soc_subsystem dut (
    .clk(clk), .rst_n(rst_n),
    .s_axi_awaddr(axil_vif.awaddr), .s_axi_awvalid(axil_vif.awvalid), .s_axi_awready(axil_vif.awready),
    .s_axi_wdata(axil_vif.wdata), .s_axi_wstrb(axil_vif.wstrb), .s_axi_wvalid(axil_vif.wvalid), .s_axi_wready(axil_vif.wready),
    .s_axi_bresp(axil_vif.bresp), .s_axi_bvalid(axil_vif.bvalid), .s_axi_bready(axil_vif.bready),
    .s_axi_araddr(axil_vif.araddr), .s_axi_arvalid(axil_vif.arvalid), .s_axi_arready(axil_vif.arready),
    .s_axi_rdata(axil_vif.rdata), .s_axi_rresp(axil_vif.rresp), .s_axi_rvalid(axil_vif.rvalid), .s_axi_rready(axil_vif.rready),
    .gpio_in(side_vif.gpio_in), .gpio_out(side_vif.gpio_out), .gpio_oe(side_vif.gpio_oe),
    .uart_rx(side_vif.uart_rx), .uart_tx(side_vif.uart_tx),
    .irq_gpio(side_vif.irq_gpio), .irq_timer(side_vif.irq_timer), .irq_uart(side_vif.irq_uart),
    .psel_gpio(side_vif.apb_psel_gpio), .psel_timer(side_vif.apb_psel_timer), .psel_uart(side_vif.apb_psel_uart),
    .penable(side_vif.apb_penable), .pwrite(side_vif.apb_pwrite),
    .paddr(side_vif.apb_paddr), .pwdata(side_vif.apb_pwdata),
    .prdata_gpio(side_vif.apb_prdata_gpio), .prdata_timer(side_vif.apb_prdata_timer), .prdata_uart(side_vif.apb_prdata_uart),
    .pready_gpio(side_vif.apb_pready_gpio), .pready_timer(side_vif.apb_pready_timer), .pready_uart(side_vif.apb_pready_uart),
    .pslverr_gpio(side_vif.apb_pslverr_gpio), .pslverr_timer(side_vif.apb_pslverr_timer), .pslverr_uart(side_vif.apb_pslverr_uart),
    .ddr_cmd_valid(side_vif.ddr_cmd_valid), .ddr_cmd(side_vif.ddr_cmd),
    .ddr_cmd_bank(side_vif.ddr_cmd_bank), .ddr_cmd_row(soc_ddr_row), .ddr_cmd_col(soc_ddr_col)
  );

  axil_sva u_axil_sva (
    .clk(clk), .rst_n(rst_n),
    .awaddr(axil_vif.awaddr), .awvalid(axil_vif.awvalid), .awready(axil_vif.awready),
    .wdata(axil_vif.wdata), .wvalid(axil_vif.wvalid), .wready(axil_vif.wready),
    .bvalid(axil_vif.bvalid), .bready(axil_vif.bready),
    .araddr(axil_vif.araddr), .arvalid(axil_vif.arvalid), .arready(axil_vif.arready),
    .rvalid(axil_vif.rvalid), .rready(axil_vif.rready)
  );
  apb_sva u_apb_sva (
    .pclk(clk), .presetn(rst_n),
    .psel(apb_sys_vif.psel), .penable(apb_sys_vif.penable), .pwrite(apb_sys_vif.pwrite),
    .paddr(apb_sys_vif.paddr), .pwdata(apb_sys_vif.pwdata), .pready(apb_sys_vif.pready)
  );
  ddr_sva u_ddr_sva (
    .clk(clk), .rst_n(rst_n),
    .cmd_valid(side_vif.ddr_cmd_valid), .cmd(side_vif.ddr_cmd), .cmd_bank(side_vif.ddr_cmd_bank)
  );
`elsif DUT_DDR
  wire [3:0] ddr_row_nc, ddr_col_nc;
  ddr_lite dut (
    .clk(clk), .rst_n(rst_n),
    .s_axi_awaddr(axil_vif.awaddr), .s_axi_awvalid(axil_vif.awvalid), .s_axi_awready(axil_vif.awready),
    .s_axi_wdata(axil_vif.wdata), .s_axi_wstrb(axil_vif.wstrb), .s_axi_wvalid(axil_vif.wvalid), .s_axi_wready(axil_vif.wready),
    .s_axi_bresp(axil_vif.bresp), .s_axi_bvalid(axil_vif.bvalid), .s_axi_bready(axil_vif.bready),
    .s_axi_araddr(axil_vif.araddr), .s_axi_arvalid(axil_vif.arvalid), .s_axi_arready(axil_vif.arready),
    .s_axi_rdata(axil_vif.rdata), .s_axi_rresp(axil_vif.rresp), .s_axi_rvalid(axil_vif.rvalid), .s_axi_rready(axil_vif.rready),
    .cmd_valid(side_vif.ddr_cmd_valid), .cmd(side_vif.ddr_cmd),
    .cmd_bank(side_vif.ddr_cmd_bank), .cmd_row(ddr_row_nc), .cmd_col(ddr_col_nc)
  );
  axil_sva u_axil_sva (
    .clk(clk), .rst_n(rst_n),
    .awaddr(axil_vif.awaddr), .awvalid(axil_vif.awvalid), .awready(axil_vif.awready),
    .wdata(axil_vif.wdata), .wvalid(axil_vif.wvalid), .wready(axil_vif.wready),
    .bvalid(axil_vif.bvalid), .bready(axil_vif.bready),
    .araddr(axil_vif.araddr), .arvalid(axil_vif.arvalid), .arready(axil_vif.arready),
    .rvalid(axil_vif.rvalid), .rready(axil_vif.rready)
  );
  ddr_sva u_ddr_sva (
    .clk(clk), .rst_n(rst_n),
    .cmd_valid(side_vif.ddr_cmd_valid), .cmd(side_vif.ddr_cmd), .cmd_bank(side_vif.ddr_cmd_bank)
  );
`elsif DUT_PCIE
  pcie_ep_lite dut (
    .clk(clk), .rst_n(rst_n),
    .s_axi_awaddr(axil_vif.awaddr), .s_axi_awvalid(axil_vif.awvalid), .s_axi_awready(axil_vif.awready),
    .s_axi_wdata(axil_vif.wdata), .s_axi_wstrb(axil_vif.wstrb), .s_axi_wvalid(axil_vif.wvalid), .s_axi_wready(axil_vif.wready),
    .s_axi_bresp(axil_vif.bresp), .s_axi_bvalid(axil_vif.bvalid), .s_axi_bready(axil_vif.bready),
    .s_axi_araddr(axil_vif.araddr), .s_axi_arvalid(axil_vif.arvalid), .s_axi_arready(axil_vif.arready),
    .s_axi_rdata(axil_vif.rdata), .s_axi_rresp(axil_vif.rresp), .s_axi_rvalid(axil_vif.rvalid), .s_axi_rready(axil_vif.rready)
  );
  axil_sva u_axil_sva (
    .clk(clk), .rst_n(rst_n),
    .awaddr(axil_vif.awaddr), .awvalid(axil_vif.awvalid), .awready(axil_vif.awready),
    .wdata(axil_vif.wdata), .wvalid(axil_vif.wvalid), .wready(axil_vif.wready),
    .bvalid(axil_vif.bvalid), .bready(axil_vif.bready),
    .araddr(axil_vif.araddr), .arvalid(axil_vif.arvalid), .arready(axil_vif.arready),
    .rvalid(axil_vif.rvalid), .rready(axil_vif.rready)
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
      .irq(side_vif.irq_timer)
    );
  `elsif DUT_UART
    apb_uart dut (
      .pclk(clk), .presetn(rst_n),
      .psel(apb_vif.psel), .penable(apb_vif.penable), .pwrite(apb_vif.pwrite),
      .paddr(apb_vif.paddr), .pwdata(apb_vif.pwdata),
      .prdata(prdata), .pready(pready), .pslverr(pslverr),
      .uart_rx(side_vif.uart_rx), .uart_tx(side_vif.uart_tx), .irq(side_vif.irq_uart)
    );
  `else
    apb_gpio dut (
      .pclk(clk), .presetn(rst_n),
      .psel(apb_vif.psel), .penable(apb_vif.penable), .pwrite(apb_vif.pwrite),
      .paddr(apb_vif.paddr), .pwdata(apb_vif.pwdata),
      .prdata(prdata), .pready(pready), .pslverr(pslverr),
      .gpio_in(side_vif.gpio_in), .gpio_out(side_vif.gpio_out), .gpio_oe(side_vif.gpio_oe),
      .irq(side_vif.irq_gpio)
    );
  `endif

  apb_sva u_apb_sva (
    .pclk(clk), .presetn(rst_n),
    .psel(apb_vif.psel), .penable(apb_vif.penable), .pwrite(apb_vif.pwrite),
    .paddr(apb_vif.paddr), .pwdata(apb_vif.pwdata), .pready(apb_vif.pready)
  );
`endif

  initial begin
    chip_cfg cfg;
    cfg = chip_cfg::type_id::create("cfg");
    cfg.apb_vif     = apb_vif;
    cfg.apb_sys_vif = apb_sys_vif;
    cfg.axil_vif    = axil_vif;
    cfg.side_vif    = side_vif;
`ifdef DUT_SOC
    cfg.bus    = BUS_AXIL;
    cfg.periph = PERIPH_SOC;
`elsif DUT_TIMER
    cfg.bus    = BUS_APB;
    cfg.periph = PERIPH_TIMER;
`elsif DUT_UART
    cfg.bus    = BUS_APB;
    cfg.periph = PERIPH_UART;
`elsif DUT_DDR
    cfg.bus    = BUS_AXIL;
    cfg.periph = PERIPH_DDR;
`elsif DUT_PCIE
    cfg.bus    = BUS_AXIL;
    cfg.periph = PERIPH_PCIE;
`else
    cfg.bus    = BUS_APB;
    cfg.periph = PERIPH_GPIO;
`endif
    uvm_config_db#(chip_cfg)::set(null, "*", "cfg", cfg);
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_vif", apb_vif);
    uvm_config_db#(virtual axil_if)::set(null, "*", "axil_vif", axil_vif);
    uvm_config_db#(virtual side_if)::set(null, "*", "side_vif", side_vif);
    run_test();
  end
endmodule
