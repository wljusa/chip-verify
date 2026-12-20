class apb_sequencer extends uvm_sequencer #(bus_txn);
  `uvm_component_utils(apb_sequencer)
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
    @(vif.drv_cb);
    vif.drv_cb.psel    <= 1'b1;
    vif.drv_cb.penable <= 1'b0;
    vif.drv_cb.pwrite  <= tr.write;
    vif.drv_cb.paddr   <= tr.addr[7:0];
    vif.drv_cb.pwdata  <= tr.data;
    @(vif.drv_cb);
    vif.drv_cb.penable <= 1'b1;
    tr.wait_cycles = 0;
    // Hold ACCESS until the slave has sampled it and PREADY is high after NBA.
    do begin
      @(posedge vif.pclk);
      #1;
      tr.wait_cycles++;
    end while (vif.pready !== 1'b1);
    tr.rdata  = vif.prdata;
    tr.slverr = vif.pslverr;
    @(vif.drv_cb);
    vif.drv_cb.psel    <= 1'b0;
    vif.drv_cb.penable <= 1'b0;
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
    bit acc;
    bit wr;
    bit [7:0] addr;
    bit [31:0] wdata;
    forever begin
      @(posedge vif.pclk);
      acc   = vif.presetn && vif.psel && vif.penable;
      wr    = vif.pwrite;
      addr  = vif.paddr;
      wdata = vif.pwdata;
      if (vif.presetn && vif.psel && !vif.penable) waits = 0;
      if (acc) waits++;
      #1;
      if (acc && vif.pready) begin
        tr = bus_txn::type_id::create("tr");
        tr.write  = wr;
        tr.addr   = {24'h0, addr};
        tr.data   = wdata;
        tr.rdata  = vif.prdata;
        tr.slverr = vif.pslverr;
        tr.wstrb  = 4'hF;
        tr.wait_cycles = waits;
        ap.write(tr);
        waits = 0;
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
