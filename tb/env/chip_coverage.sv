class chip_coverage extends uvm_component;
  `uvm_component_utils(chip_coverage)
  uvm_analysis_imp #(bus_txn, chip_coverage) imp;
  virtual side_if side_vif;
  periph_e periph;
  string cov_path;

  bit        cv_write;
  bit        cv_err;
  bit        cv_wait;
  bit [3:0]  cv_wstrb;
  int        cv_region;
  bit        cv_irq_gpio, cv_irq_timer, cv_irq_uart;
  bit [2:0]  cv_ddr_cmd;
  bit [1:0]  cv_ddr_bank;
  bit [3:0]  cv_pcie_tlp;
  bit        cv_pcie_ur;
  bit hit_rd, hit_wr, hit_okay, hit_err, hit_nowait, hit_wait;
  bit hit_strb_full, hit_strb_part;
  bit hit_gpio, hit_timer, hit_uart, hit_ddr, hit_pcie, hit_unmap;
  bit hit_irq_gpio_off, hit_irq_gpio_on, hit_irq_timer_off, hit_irq_timer_on;
  bit hit_irq_uart_off, hit_irq_uart_on;
  bit hit_ddr_act, hit_ddr_rd, hit_ddr_wr, hit_ddr_pre;
  bit hit_pcie_cfgrd, hit_pcie_cfgwr, hit_pcie_memrd, hit_pcie_memwr, hit_pcie_bad;
  bit hit_pcie_ok, hit_pcie_ur;

  covergroup bus_cg;
    cp_write:  coverpoint cv_write { bins rd = {0}; bins wr = {1}; }
    cp_err:    coverpoint cv_err   { bins okay = {0}; bins err = {1}; }
    cp_wait:   coverpoint cv_wait  { bins nowait = {0}; bins waitd = {1}; }
    cp_wstrb:  coverpoint cv_wstrb {
      bins full = {4'hF};
      bins part = {[4'h1:4'hE]};
    }
    cp_region: coverpoint cv_region {
      bins gpio = {0}; bins timer = {1}; bins uart = {2};
      bins ddr = {3}; bins pcie = {4}; bins unmap = {5};
    }
    x_dir_region: cross cp_write, cp_region;
    x_err_region: cross cp_err, cp_region;
  endgroup

  covergroup irq_cg;
    cp_gpio:  coverpoint cv_irq_gpio  { bins off = {0}; bins on = {1}; }
    cp_timer: coverpoint cv_irq_timer { bins off = {0}; bins on = {1}; }
    cp_uart:  coverpoint cv_irq_uart  { bins off = {0}; bins on = {1}; }
  endgroup

  covergroup ddr_cg;
    cp_cmd:  coverpoint cv_ddr_cmd {
      bins act = {3'd1}; bins rd = {3'd2}; bins wr = {3'd3}; bins pre = {3'd4};
    }
    cp_bank: coverpoint cv_ddr_bank { bins b[] = {[0:3]}; }
    x_cmd_bank: cross cp_cmd, cp_bank;
  endgroup

  covergroup pcie_cg;
    cp_tlp: coverpoint cv_pcie_tlp {
      bins cfgrd = {0}; bins cfgwr = {1}; bins memrd = {2}; bins memwr = {3}; bins bad = {[4:15]};
    }
    cp_ur: coverpoint cv_pcie_ur { bins ok = {0}; bins ur = {1}; }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    imp = new("imp", this);
    cov_path = "coverage.txt";
    bus_cg = new();
    irq_cg = new();
    ddr_cg = new();
    pcie_cg = new();
  endfunction

  function int region_of(bit [31:0] addr);
    if (periph == PERIPH_GPIO) return 0;
    if (periph == PERIPH_TIMER) return 1;
    if (periph == PERIPH_UART) return 2;
    if (periph == PERIPH_DDR) return 3;
    if (periph == PERIPH_PCIE) return 4;
    if (addr[31:16] == 0 && addr[15:12] <= 2) return addr[15:12];
    if (addr[31:12] == 20'h00003 || addr[31:28] == 4'h8) return 3;
    if (addr[31:12] == 20'h00004 || addr[31:12] == 20'h00005 || addr[31:28] == 4'h9) return 4;
    return 5;
  endfunction

  function void write(bus_txn tr);
    cv_write  = tr.write;
    cv_err    = tr.slverr;
    cv_wait   = (tr.wait_cycles > 1);
    cv_wstrb  = tr.wstrb;
    cv_region = region_of(tr.addr);
    bus_cg.sample();
    if (tr.write) hit_wr = 1; else hit_rd = 1;
    if (tr.slverr) hit_err = 1; else hit_okay = 1;
    if (tr.wait_cycles > 1) hit_wait = 1; else hit_nowait = 1;
    if (tr.wstrb == 4'hF) hit_strb_full = 1;
    else if (tr.wstrb != 4'h0) hit_strb_part = 1;
    case (cv_region)
      0: hit_gpio = 1;
      1: hit_timer = 1;
      2: hit_uart = 1;
      3: hit_ddr = 1;
      4: hit_pcie = 1;
      default: hit_unmap = 1;
    endcase
    if (periph == PERIPH_PCIE || periph == PERIPH_SOC) begin
      if (tr.write && tr.addr[15:12] == 4'h5 && tr.addr[7:0] == 8'h00 && tr.data[8]) begin
        cv_pcie_tlp = tr.data[3:0];
        cv_pcie_ur  = (tr.data[3:0] > 3);
        pcie_cg.sample();
        case (cv_pcie_tlp)
          0: hit_pcie_cfgrd = 1;
          1: hit_pcie_cfgwr = 1;
          2: hit_pcie_memrd = 1;
          3: hit_pcie_memwr = 1;
          default: hit_pcie_bad = 1;
        endcase
        if (cv_pcie_ur) hit_pcie_ur = 1; else hit_pcie_ok = 1;
      end
    end
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(posedge side_vif.clk);
      if (side_vif.rst_n) begin
        cv_irq_gpio  = side_vif.irq_gpio;
        cv_irq_timer = side_vif.irq_timer;
        cv_irq_uart  = side_vif.irq_uart;
        irq_cg.sample();
        if (cv_irq_gpio) hit_irq_gpio_on = 1; else hit_irq_gpio_off = 1;
        if (cv_irq_timer) hit_irq_timer_on = 1; else hit_irq_timer_off = 1;
        if (cv_irq_uart) hit_irq_uart_on = 1; else hit_irq_uart_off = 1;
        if (side_vif.ddr_cmd_valid) begin
          cv_ddr_cmd  = side_vif.ddr_cmd;
          cv_ddr_bank = side_vif.ddr_cmd_bank;
          ddr_cg.sample();
          case (cv_ddr_cmd)
            3'd1: hit_ddr_act = 1;
            3'd2: hit_ddr_rd = 1;
            3'd3: hit_ddr_wr = 1;
            3'd4: hit_ddr_pre = 1;
            default: ;
          endcase
        end
      end
    end
  endtask

  function void dump_hit(int fd, string name, bit hit);
    $fwrite(fd, "bin %s %0d\n", name, hit);
  endfunction

  function void report_phase(uvm_phase phase);
    int fd;
    real bus_pct, irq_pct, ddr_pct, pcie_pct, avg;
    bus_pct  = bus_cg.get_coverage();
    irq_pct  = irq_cg.get_coverage();
    ddr_pct  = ddr_cg.get_coverage();
    pcie_pct = pcie_cg.get_coverage();
    avg = (bus_pct + irq_pct + ddr_pct + pcie_pct) / 4.0;
    fd = $fopen(cov_path, "w");
    if (fd) begin
      $fwrite(fd, "func_bus %.2f\n", bus_pct);
      $fwrite(fd, "func_irq %.2f\n", irq_pct);
      $fwrite(fd, "func_ddr %.2f\n", ddr_pct);
      $fwrite(fd, "func_pcie %.2f\n", pcie_pct);
      $fwrite(fd, "func_avg %.2f\n", avg);
      dump_hit(fd, "bus_rd", hit_rd);
      dump_hit(fd, "bus_wr", hit_wr);
      dump_hit(fd, "bus_okay", hit_okay);
      dump_hit(fd, "bus_err", hit_err);
      dump_hit(fd, "bus_nowait", hit_nowait);
      dump_hit(fd, "bus_wait", hit_wait);
      dump_hit(fd, "bus_strb_full", hit_strb_full);
      dump_hit(fd, "bus_strb_part", hit_strb_part);
      dump_hit(fd, "reg_gpio", hit_gpio);
      dump_hit(fd, "reg_timer", hit_timer);
      dump_hit(fd, "reg_uart", hit_uart);
      dump_hit(fd, "reg_ddr", hit_ddr);
      dump_hit(fd, "reg_pcie", hit_pcie);
      dump_hit(fd, "reg_unmap", hit_unmap);
      dump_hit(fd, "irq_gpio_off", hit_irq_gpio_off);
      dump_hit(fd, "irq_gpio_on", hit_irq_gpio_on);
      dump_hit(fd, "irq_timer_off", hit_irq_timer_off);
      dump_hit(fd, "irq_timer_on", hit_irq_timer_on);
      dump_hit(fd, "irq_uart_off", hit_irq_uart_off);
      dump_hit(fd, "irq_uart_on", hit_irq_uart_on);
      dump_hit(fd, "ddr_act", hit_ddr_act);
      dump_hit(fd, "ddr_rd", hit_ddr_rd);
      dump_hit(fd, "ddr_wr", hit_ddr_wr);
      dump_hit(fd, "ddr_pre", hit_ddr_pre);
      dump_hit(fd, "pcie_cfgrd", hit_pcie_cfgrd);
      dump_hit(fd, "pcie_cfgwr", hit_pcie_cfgwr);
      dump_hit(fd, "pcie_memrd", hit_pcie_memrd);
      dump_hit(fd, "pcie_memwr", hit_pcie_memwr);
      dump_hit(fd, "pcie_bad", hit_pcie_bad);
      dump_hit(fd, "pcie_ok", hit_pcie_ok);
      dump_hit(fd, "pcie_ur", hit_pcie_ur);
      $fclose(fd);
    end
    `uvm_info("COV", $sformatf("func_avg=%.2f bus=%.2f irq=%.2f ddr=%.2f pcie=%.2f",
                               avg, bus_pct, irq_pct, ddr_pct, pcie_pct), UVM_LOW)
  endfunction
endclass
