package chip_verify_pkg;
  import uvm_pkg::*;
  import ref_model_dpi::*;
  `include "uvm_macros.svh"

  typedef enum { BUS_APB, BUS_AXIL } bus_e;
  typedef enum { PERIPH_GPIO, PERIPH_TIMER, PERIPH_UART, PERIPH_SOC } periph_e;

  class bus_txn extends uvm_sequence_item;
    rand bit        write;
    rand bit [31:0] addr;
    rand bit [31:0] data;
    bit      [31:0] rdata;
    bit             slverr;
    int             wait_cycles;

    `uvm_object_utils_begin(bus_txn)
      `uvm_field_int(write, UVM_ALL_ON)
      `uvm_field_int(addr, UVM_ALL_ON)
      `uvm_field_int(data, UVM_ALL_ON)
      `uvm_field_int(rdata, UVM_ALL_ON)
      `uvm_field_int(slverr, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "bus_txn");
      super.new(name);
    endfunction
  endclass

  class chip_cfg extends uvm_object;
    bus_e    bus;
    periph_e periph;
    virtual apb_if  apb_vif;
    virtual axil_if axil_vif;
    `uvm_object_utils(chip_cfg)
    function new(string name = "chip_cfg");
      super.new(name);
    endfunction
  endclass

  class apb_sequencer extends uvm_sequencer #(bus_txn);
    `uvm_component_utils(apb_sequencer)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
  endclass

  class axil_sequencer extends uvm_sequencer #(bus_txn);
    `uvm_component_utils(axil_sequencer)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
  endclass

  class apb_driver extends uvm_driver #(bus_txn);
    `uvm_component_utils(apb_driver)
    virtual apb_if vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", vif))
        `uvm_fatal("NOVIF", "apb_vif not set")
    endfunction

    task run_phase(uvm_phase phase);
      vif.psel    <= 1'b0;
      vif.penable <= 1'b0;
      vif.pwrite  <= 1'b0;
      vif.paddr   <= '0;
      vif.pwdata  <= '0;
      wait (vif.presetn === 1'b1);
      forever begin
        seq_item_port.get_next_item(req);
        drive_one(req);
        seq_item_port.item_done();
      end
    endtask

    task drive_one(bus_txn tr);
      @(posedge vif.pclk);
      vif.psel    <= 1'b1;
      vif.penable <= 1'b0;
      vif.pwrite  <= tr.write;
      vif.paddr   <= tr.addr[7:0];
      vif.pwdata  <= tr.data;
      @(posedge vif.pclk);
      vif.penable <= 1'b1;
      tr.wait_cycles = 0;
      @(posedge vif.pclk);
      #1;
      tr.wait_cycles++;
      while (vif.pready !== 1'b1) begin
        @(posedge vif.pclk);
        #1;
        tr.wait_cycles++;
      end
      tr.rdata  = vif.prdata;
      tr.slverr = vif.pslverr;
      @(posedge vif.pclk);
      vif.psel    <= 1'b0;
      vif.penable <= 1'b0;
    endtask
  endclass

  class apb_monitor extends uvm_monitor;
    `uvm_component_utils(apb_monitor)
    virtual apb_if vif;
    uvm_analysis_port #(bus_txn) ap;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", vif))
        `uvm_fatal("NOVIF", "apb_vif not set")
    endfunction

    task run_phase(uvm_phase phase);
      bus_txn tr;
      int waits;
      forever begin
        @(posedge vif.pclk);
        #1;
        if (vif.presetn && vif.psel && !vif.penable) waits = 0;
        if (vif.presetn && vif.psel && vif.penable) waits++;
        if (vif.presetn && vif.psel && vif.penable && vif.pready) begin
          tr = bus_txn::type_id::create("tr");
          tr.write  = vif.pwrite;
          tr.addr   = {24'h0, vif.paddr};
          tr.data   = vif.pwdata;
          tr.rdata  = vif.prdata;
          tr.slverr = vif.pslverr;
          tr.wait_cycles = waits;
          ap.write(tr);
          while (vif.psel && vif.penable) @(posedge vif.pclk);
        end
      end
    endtask
  endclass

  class apb_agent extends uvm_agent;
    `uvm_component_utils(apb_agent)
    apb_sequencer sqr;
    apb_driver    drv;
    apb_monitor   mon;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      mon = apb_monitor::type_id::create("mon", this);
      if (get_is_active() == UVM_ACTIVE) begin
        sqr = apb_sequencer::type_id::create("sqr", this);
        drv = apb_driver::type_id::create("drv", this);
      end
    endfunction

    function void connect_phase(uvm_phase phase);
      if (get_is_active() == UVM_ACTIVE)
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass

  class axil_driver extends uvm_driver #(bus_txn);
    `uvm_component_utils(axil_driver)
    virtual axil_if vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual axil_if)::get(this, "", "axil_vif", vif))
        `uvm_fatal("NOVIF", "axil_vif not set")
    endfunction

    task run_phase(uvm_phase phase);
      vif.awvalid <= 1'b0;
      vif.wvalid  <= 1'b0;
      vif.bready  <= 1'b0;
      vif.arvalid <= 1'b0;
      vif.rready  <= 1'b0;
      vif.wstrb   <= 4'hF;
      wait (vif.rst_n === 1'b1);
      forever begin
        seq_item_port.get_next_item(req);
        if (req.write) drive_write(req);
        else drive_read(req);
        seq_item_port.item_done();
      end
    endtask

    task drive_write(bus_txn tr);
      @(posedge vif.clk);
      vif.awaddr  <= tr.addr;
      vif.awvalid <= 1'b1;
      vif.wdata   <= tr.data;
      vif.wstrb   <= 4'hF;
      vif.wvalid  <= 1'b1;
      vif.bready  <= 1'b1;
      tr.wait_cycles = 0;
      do begin
        @(posedge vif.clk);
        tr.wait_cycles++;
      end while (!(vif.awready && vif.wready));
      vif.awvalid <= 1'b0;
      vif.wvalid  <= 1'b0;
      do begin
        @(posedge vif.clk);
        tr.wait_cycles++;
      end while (!vif.bvalid);
      tr.slverr = (vif.bresp != 2'b00);
      @(posedge vif.clk);
      vif.bready <= 1'b0;
    endtask

    task drive_read(bus_txn tr);
      @(posedge vif.clk);
      vif.araddr  <= tr.addr;
      vif.arvalid <= 1'b1;
      vif.rready  <= 1'b1;
      tr.wait_cycles = 0;
      do begin
        @(posedge vif.clk);
        tr.wait_cycles++;
      end while (!vif.arready);
      vif.arvalid <= 1'b0;
      do begin
        @(posedge vif.clk);
        tr.wait_cycles++;
      end while (!vif.rvalid);
      tr.rdata  = vif.rdata;
      tr.slverr = (vif.rresp != 2'b00);
      @(posedge vif.clk);
      vif.rready <= 1'b0;
    endtask
  endclass

  class axil_monitor extends uvm_monitor;
    `uvm_component_utils(axil_monitor)
    virtual axil_if vif;
    uvm_analysis_port #(bus_txn) ap;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(virtual axil_if)::get(this, "", "axil_vif", vif))
        `uvm_fatal("NOVIF", "axil_vif not set")
    endfunction

    task run_phase(uvm_phase phase);
      bus_txn tr;
      bit wr_done, rd_done;
      bit [31:0] awaddr_q, wdata_q, araddr_q;
      wr_done = 0;
      rd_done = 0;
      forever begin
        @(posedge vif.clk);
        if (!vif.rst_n) begin
          wr_done = 0;
          rd_done = 0;
        end else begin
          if (vif.awvalid && vif.awready) awaddr_q = vif.awaddr;
          if (vif.wvalid && vif.wready) wdata_q = vif.wdata;
          if (vif.awvalid && vif.awready && vif.wvalid && vif.wready) wr_done = 1;
          else if (vif.awvalid && vif.awready) wr_done = 1;
          if (vif.bvalid && vif.bready && wr_done) begin
            tr = bus_txn::type_id::create("tr");
            tr.write  = 1;
            tr.addr   = awaddr_q;
            tr.data   = wdata_q;
            tr.slverr = (vif.bresp != 2'b00);
            ap.write(tr);
            wr_done = 0;
          end
          if (vif.arvalid && vif.arready) begin
            araddr_q = vif.araddr;
            rd_done = 1;
          end
          if (vif.rvalid && vif.rready && rd_done) begin
            tr = bus_txn::type_id::create("tr");
            tr.write  = 0;
            tr.addr   = araddr_q;
            tr.rdata  = vif.rdata;
            tr.slverr = (vif.rresp != 2'b00);
            ap.write(tr);
            rd_done = 0;
          end
        end
      end
    endtask
  endclass

  class axil_agent extends uvm_agent;
    `uvm_component_utils(axil_agent)
    axil_sequencer sqr;
    axil_driver    drv;
    axil_monitor   mon;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      mon = axil_monitor::type_id::create("mon", this);
      if (get_is_active() == UVM_ACTIVE) begin
        sqr = axil_sequencer::type_id::create("sqr", this);
        drv = axil_driver::type_id::create("drv", this);
      end
    endfunction

    function void connect_phase(uvm_phase phase);
      if (get_is_active() == UVM_ACTIVE)
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass

  class chip_scoreboard extends uvm_component;
    `uvm_component_utils(chip_scoreboard)
    uvm_analysis_imp #(bus_txn, chip_scoreboard) imp;
    int unsigned checks;
    int unsigned errors;
    periph_e periph;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      imp = new("imp", this);
    endfunction

    function void write(bus_txn tr);
      bit expect_err;
      int unsigned exp;
      expect_err = !ref_addr_ok(tr.addr);
      checks++;
      if (tr.slverr != expect_err) begin
        errors++;
        `uvm_error("SCB", $sformatf("addr=0x%0h write=%0d slverr=%0d expect_err=%0d",
                                    tr.addr, tr.write, tr.slverr, expect_err))
      end
      if (tr.write) begin
        if (!tr.slverr) ref_write(tr.addr, tr.data);
      end else if (!tr.slverr && should_check_rdata(tr.addr)) begin
        exp = ref_read(tr.addr);
        if (tr.rdata !== exp) begin
          errors++;
          `uvm_error("SCB", $sformatf("rdata mismatch addr=0x%0h got=0x%0h exp=0x%0h",
                                      tr.addr, tr.rdata, exp))
        end
      end
    endfunction

    function bit should_check_rdata(bit [31:0] addr);
      int sel;
      bit [7:0] a;
      a = addr[7:0];
      if (periph == PERIPH_SOC) sel = addr[15:12];
      else sel = periph;
      if (sel == PERIPH_GPIO) return (a != 8'h10);
      if (sel == PERIPH_TIMER) return (a == 8'h00 || a == 8'h04);
      if (sel == PERIPH_UART) return (a == 8'h04 || a == 8'h0C);
      return 0;
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("SCB", $sformatf("checks=%0d errors=%0d", checks, errors), UVM_LOW)
    endfunction
  endclass

  class chip_coverage extends uvm_component;
    `uvm_component_utils(chip_coverage)
    uvm_analysis_imp #(bus_txn, chip_coverage) imp;
    int unsigned wr_cnt, rd_cnt, err_cnt, wait_cnt;
    int unsigned gpio_cnt, timer_cnt, uart_cnt, unmap_cnt;
    string cov_path;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      imp = new("imp", this);
      cov_path = "coverage.txt";
    endfunction

    function void write(bus_txn tr);
      int sel;
      if (tr.write) wr_cnt++; else rd_cnt++;
      if (tr.slverr) err_cnt++;
      if (tr.wait_cycles > 1) wait_cnt++;
      sel = tr.addr[15:12];
      if (tr.addr[31:8] == 0) begin
        // Module-level APB addresses only use the low 8 bits.
        if (tr.addr[7:0] <= 8'h10) gpio_cnt++;
        else unmap_cnt++;
      end else if (sel == 0) gpio_cnt++;
      else if (sel == 1) timer_cnt++;
      else if (sel == 2) uart_cnt++;
      else unmap_cnt++;
    endfunction

    function void report_phase(uvm_phase phase);
      int fd;
      int hit;
      hit = (wr_cnt > 0) + (rd_cnt > 0) + (err_cnt > 0) + (wait_cnt > 0) +
            (gpio_cnt > 0) + (timer_cnt > 0) + (uart_cnt > 0);
      fd = $fopen(cov_path, "w");
      if (fd) begin
        $fwrite(fd, "write %0d\n", wr_cnt);
        $fwrite(fd, "read %0d\n", rd_cnt);
        $fwrite(fd, "error %0d\n", err_cnt);
        $fwrite(fd, "wait %0d\n", wait_cnt);
        $fwrite(fd, "gpio %0d\n", gpio_cnt);
        $fwrite(fd, "timer %0d\n", timer_cnt);
        $fwrite(fd, "uart %0d\n", uart_cnt);
        $fwrite(fd, "unmap %0d\n", unmap_cnt);
        $fwrite(fd, "bins_hit %0d\n", hit);
        $fwrite(fd, "bins_total 7\n");
        $fclose(fd);
      end
      `uvm_info("COV", $sformatf("bins_hit=%0d/7 wr=%0d rd=%0d err=%0d",
                                 hit, wr_cnt, rd_cnt, err_cnt), UVM_LOW)
    endfunction
  endclass

  class chip_env extends uvm_env;
    `uvm_component_utils(chip_env)
    chip_cfg        cfg;
    apb_agent       apb;
    axil_agent      axil;
    chip_scoreboard scb;
    chip_coverage   cov;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db#(chip_cfg)::get(this, "", "cfg", cfg))
        `uvm_fatal("NOCFG", "chip_cfg not set")
      scb = chip_scoreboard::type_id::create("scb", this);
      cov = chip_coverage::type_id::create("cov", this);
      scb.periph = cfg.periph;
      if (cfg.bus == BUS_APB)
        apb = apb_agent::type_id::create("apb", this);
      else
        axil = axil_agent::type_id::create("axil", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      if (cfg.bus == BUS_APB) begin
        apb.mon.ap.connect(scb.imp);
        apb.mon.ap.connect(cov.imp);
      end else begin
        axil.mon.ap.connect(scb.imp);
        axil.mon.ap.connect(cov.imp);
      end
    endfunction
  endclass

  class bus_seq extends uvm_sequence #(bus_txn);
    `uvm_object_utils(bus_seq)
    function new(string name = "bus_seq");
      super.new(name);
    endfunction

    task body();
    endtask

    task write_reg(bit [31:0] addr, bit [31:0] data);
      bus_txn tr = bus_txn::type_id::create("tr");
      start_item(tr);
      tr.write = 1;
      tr.addr  = addr;
      tr.data  = data;
      finish_item(tr);
    endtask

    task read_reg(bit [31:0] addr, output bit [31:0] data, output bit slverr);
      bus_txn tr = bus_txn::type_id::create("tr");
      start_item(tr);
      tr.write = 0;
      tr.addr  = addr;
      tr.data  = 0;
      finish_item(tr);
      data   = tr.rdata;
      slverr = tr.slverr;
    endtask
  endclass

  `include "tests/chip_tests.svh"
endpackage
