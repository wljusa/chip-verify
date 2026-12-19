module apb_sva (
    input logic        pclk,
    input logic        presetn,
    input logic        psel,
    input logic        penable,
    input logic        pwrite,
    input logic [7:0]  paddr,
    input logic [31:0] pwdata,
    input logic        pready
);
  // SETUP must be followed by ACCESS on the next cycle.
  property p_setup_then_access;
    @(posedge pclk) disable iff (!presetn)
      (psel && !penable) |=> (psel && penable);
  endproperty
  assert property (p_setup_then_access)
    else $error("APB: SETUP was not followed by ACCESS");

  // ACCESS must hold until PREADY.
  property p_access_hold;
    @(posedge pclk) disable iff (!presetn)
      (psel && penable && !pready) |=> (psel && penable);
  endproperty
  assert property (p_access_hold)
    else $error("APB: ACCESS dropped before PREADY");

  // Address and write data stay stable through ACCESS.
  property p_ctrl_stable;
    @(posedge pclk) disable iff (!presetn)
      (psel && penable && !pready) |=> ($stable(paddr) && $stable(pwrite) && $stable(pwdata));
  endproperty
  assert property (p_ctrl_stable)
    else $error("APB: control changed while waiting for PREADY");
endmodule
