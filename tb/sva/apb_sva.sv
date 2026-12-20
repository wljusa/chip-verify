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
  logic        setup_d;
  logic        wait_d;
  logic        pwrite_d;
  logic [7:0]  paddr_d;
  logic [31:0] pwdata_d;

  // Check after NBA so a wait-state slave's registered PREADY is visible.
  always @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
      setup_d  <= 1'b0;
      wait_d   <= 1'b0;
      pwrite_d <= 1'b0;
      paddr_d  <= 8'h0;
      pwdata_d <= 32'h0;
    end else begin
      #1;
      if (setup_d && !(psel && penable))
        $error("APB: SETUP was not followed by ACCESS");
      if (wait_d && !(psel && penable))
        $error("APB: ACCESS dropped before PREADY");
      if (wait_d && (pwrite !== pwrite_d || paddr !== paddr_d || pwdata !== pwdata_d))
        $error("APB: control changed while waiting for PREADY");
      setup_d  <= psel && !penable;
      wait_d   <= psel && penable && !pready;
      pwrite_d <= pwrite;
      paddr_d  <= paddr;
      pwdata_d <= pwdata;
    end
  end
endmodule
