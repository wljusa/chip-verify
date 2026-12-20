interface apb_if (input logic pclk, input logic presetn);
  logic        psel;
  logic        penable;
  logic        pwrite;
  logic [7:0]  paddr;
  logic [31:0] pwdata;
  logic [31:0] prdata;
  logic        pready;
  logic        pslverr;

  // Drive on negedge so the slave samples stable SETUP/ACCESS values at posedge.
  clocking drv_cb @(negedge pclk);
    default input #1step output #0;
    output psel, penable, pwrite, paddr, pwdata;
    input  prdata, pready, pslverr;
  endclocking

  clocking mon_cb @(posedge pclk);
    default input #1step;
    input psel, penable, pwrite, paddr, pwdata, prdata, pready, pslverr;
  endclocking

  modport drv (clocking drv_cb, input pclk, presetn);
  modport mon (clocking mon_cb, input pclk, presetn);
endinterface
