package chip_verify_pkg;
  import uvm_pkg::*;
  import ref_model_dpi::*;
  `include "uvm_macros.svh"

  typedef enum { BUS_APB, BUS_AXIL } bus_e;
  typedef enum { PERIPH_GPIO, PERIPH_TIMER, PERIPH_UART, PERIPH_SOC, PERIPH_DDR, PERIPH_PCIE } periph_e;

  `include "agents/bus_txn.sv"
  `include "agents/chip_cfg.sv"
  `include "agents/apb_agent.sv"
  `include "agents/axil_agent.sv"
  `include "agents/side_irq.sv"
  `include "ral/chip_ral.sv"
  `include "env/chip_scoreboard.sv"
  `include "env/chip_coverage.sv"
  `include "env/chip_env.sv"
  `include "seq/bus_seq.sv"
  `include "tests/chip_tests.svh"
endpackage
