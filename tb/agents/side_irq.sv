class side_sequencer extends uvm_sequencer #(side_txn);
  `uvm_component_utils(side_sequencer)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass

class side_driver extends uvm_driver #(side_txn);
  `uvm_component_utils(side_driver)
  virtual side_if vif;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual side_if)::get(this, "", "side_vif", vif))
      `uvm_fatal("NOVIF", "side_vif not set")
  endfunction
  task run_phase(uvm_phase phase);
    forever begin
      seq_item_port.get_next_item(req);
      @(negedge vif.clk);
      vif.gpio_in = req.gpio_in;
      vif.uart_rx = req.uart_rx;
      seq_item_port.item_done();
    end
  endtask
endclass

class side_agent extends uvm_agent;
  `uvm_component_utils(side_agent)
  side_sequencer sqr;
  side_driver    drv;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (get_is_active() == UVM_ACTIVE) begin
      sqr = side_sequencer::type_id::create("sqr", this);
      drv = side_driver::type_id::create("drv", this);
    end
  endfunction
  function void connect_phase(uvm_phase phase);
    if (get_is_active() == UVM_ACTIVE)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass

class soc_apb_monitor extends uvm_monitor;
  `uvm_component_utils(soc_apb_monitor)
  virtual side_if vif;
  uvm_analysis_port #(bus_txn) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual side_if)::get(this, "", "side_vif", vif))
      `uvm_fatal("NOVIF", "side_vif not set")
  endfunction
  task run_phase(uvm_phase phase);
    bus_txn tr;
    bit acc, wr, pready, pslverr;
    bit [7:0] addr;
    bit [31:0] wdata, rdata;
    int waits;
    forever begin
      @(posedge vif.clk);
      #1;
      acc = vif.rst_n && (vif.apb_psel_gpio || vif.apb_psel_timer || vif.apb_psel_uart) &&
            vif.apb_penable;
      wr = vif.apb_pwrite;
      addr = vif.apb_paddr;
      wdata = vif.apb_pwdata;
      if (vif.rst_n && (vif.apb_psel_gpio || vif.apb_psel_timer || vif.apb_psel_uart) &&
          !vif.apb_penable)
        waits = 0;
      if (acc) waits++;
      if (vif.apb_psel_timer) begin
        pready = vif.apb_pready_timer;
        pslverr = vif.apb_pslverr_timer;
        rdata = vif.apb_prdata_timer;
      end else if (vif.apb_psel_uart) begin
        pready = vif.apb_pready_uart;
        pslverr = vif.apb_pslverr_uart;
        rdata = vif.apb_prdata_uart;
      end else begin
        pready = vif.apb_pready_gpio;
        pslverr = vif.apb_pslverr_gpio;
        rdata = vif.apb_prdata_gpio;
      end
      if (acc && pready) begin
        tr = bus_txn::type_id::create("tr");
        tr.write = wr;
        if (vif.apb_psel_timer) tr.addr = {16'h0, 4'h1, 4'h0, addr};
        else if (vif.apb_psel_uart) tr.addr = {16'h0, 4'h2, 4'h0, addr};
        else tr.addr = {24'h0, addr};
        tr.data = wdata;
        tr.rdata = rdata;
        tr.slverr = pslverr;
        tr.wstrb = 4'hF;
        tr.wait_cycles = waits;
        ap.write(tr);
        waits = 0;
      end
    end
  endtask
endclass

class irq_monitor extends uvm_monitor;
  `uvm_component_utils(irq_monitor)
  virtual side_if vif;
  uvm_analysis_port #(irq_txn) ap;
  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual side_if)::get(this, "", "side_vif", vif))
      `uvm_fatal("NOVIF", "side_vif not set")
  endfunction
  task run_phase(uvm_phase phase);
    irq_txn tr;
    forever begin
      @(posedge vif.clk);
      #1;
      if (vif.rst_n) begin
        tr = irq_txn::type_id::create("tr");
        tr.irq_gpio  = vif.irq_gpio;
        tr.irq_timer = vif.irq_timer;
        tr.irq_uart  = vif.irq_uart;
        ap.write(tr);
        if (vif.ddr_cmd_valid)
          ref_note_ddr_cmd(vif.ddr_cmd, vif.ddr_cmd_bank);
      end
    end
  endtask
endclass
