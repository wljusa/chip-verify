module axil_sva (
    input logic        clk,
    input logic        rst_n,
    input logic [31:0] awaddr,
    input logic        awvalid,
    input logic        awready,
    input logic [31:0] wdata,
    input logic        wvalid,
    input logic        wready,
    input logic        bvalid,
    input logic        bready,
    input logic [31:0] araddr,
    input logic        arvalid,
    input logic        arready,
    input logic        rvalid,
    input logic        rready
);
  property p_aw_hold;
    @(posedge clk) disable iff (!rst_n)
      (awvalid && !awready) |=> (awvalid && $stable(awaddr));
  endproperty
  assert property (p_aw_hold)
    else $error("AXI-Lite: AWVALID/AWADDR changed before AWREADY");

  property p_w_hold;
    @(posedge clk) disable iff (!rst_n)
      (wvalid && !wready) |=> (wvalid && $stable(wdata));
  endproperty
  assert property (p_w_hold)
    else $error("AXI-Lite: WVALID/WDATA changed before WREADY");

  property p_ar_hold;
    @(posedge clk) disable iff (!rst_n)
      (arvalid && !arready) |=> (arvalid && $stable(araddr));
  endproperty
  assert property (p_ar_hold)
    else $error("AXI-Lite: ARVALID/ARADDR changed before ARREADY");

  property p_b_hold;
    @(posedge clk) disable iff (!rst_n)
      (bvalid && !bready) |=> bvalid;
  endproperty
  assert property (p_b_hold)
    else $error("AXI-Lite: BVALID dropped before BREADY");

  property p_r_hold;
    @(posedge clk) disable iff (!rst_n)
      (rvalid && !rready) |=> rvalid;
  endproperty
  assert property (p_r_hold)
    else $error("AXI-Lite: RVALID dropped before RREADY");
endmodule
