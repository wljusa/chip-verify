class axil_sequencer extends uvm_sequencer #(bus_txn);
  `uvm_component_utils(axil_sequencer)
  function new(string name, uvm_component parent);
    super.new(name, parent);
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
    vif.drv_cb.awvalid <= 1'b0;
    vif.drv_cb.wvalid  <= 1'b0;
    vif.drv_cb.bready  <= 1'b0;
    vif.drv_cb.arvalid <= 1'b0;
    vif.drv_cb.rready  <= 1'b0;
    vif.drv_cb.wstrb   <= 4'hF;
    wait (vif.rst_n === 1'b1);
    forever begin
      seq_item_port.get_next_item(req);
      if (req.write) drive_write(req);
      else drive_read(req);
      seq_item_port.item_done();
    end
  endtask

  task drive_write(bus_txn tr);
    bit aw_done, w_done;
    tr.wait_cycles = 0;
    aw_done = 0;
    w_done = 0;
    fork
      begin
        repeat (tr.aw_delay) @(vif.drv_cb);
        @(vif.drv_cb);
        vif.drv_cb.awaddr  <= tr.addr;
        vif.drv_cb.awvalid <= 1'b1;
        do @(vif.drv_cb); while (!vif.drv_cb.awready);
        vif.drv_cb.awvalid <= 1'b0;
        aw_done = 1;
      end
      begin
        repeat (tr.w_delay) @(vif.drv_cb);
        @(vif.drv_cb);
        vif.drv_cb.wdata  <= tr.data;
        vif.drv_cb.wstrb  <= tr.wstrb;
        vif.drv_cb.wvalid <= 1'b1;
        do @(vif.drv_cb); while (!vif.drv_cb.wready);
        vif.drv_cb.wvalid <= 1'b0;
        w_done = 1;
      end
    join
    repeat (tr.resp_delay) @(vif.drv_cb);
    @(vif.drv_cb);
    vif.drv_cb.bready <= 1'b1;
    do begin
      @(vif.drv_cb);
      tr.wait_cycles++;
    end while (!vif.drv_cb.bvalid);
    tr.slverr = (vif.drv_cb.bresp != 2'b00);
    @(vif.drv_cb);
    vif.drv_cb.bready <= 1'b0;
  endtask

  task drive_read(bus_txn tr);
    tr.wait_cycles = 0;
    @(vif.drv_cb);
    vif.drv_cb.araddr  <= tr.addr;
    vif.drv_cb.arvalid <= 1'b1;
    do @(vif.drv_cb); while (!vif.drv_cb.arready);
    vif.drv_cb.arvalid <= 1'b0;
    repeat (tr.resp_delay) @(vif.drv_cb);
    @(vif.drv_cb);
    vif.drv_cb.rready <= 1'b1;
    do begin
      @(vif.drv_cb);
      tr.wait_cycles++;
    end while (!vif.drv_cb.rvalid);
    tr.rdata  = vif.drv_cb.rdata;
    tr.slverr = (vif.drv_cb.rresp != 2'b00);
    @(vif.drv_cb);
    vif.drv_cb.rready <= 1'b0;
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
    bit aw_done, w_done, rd_done;
    bit [31:0] awaddr_q, wdata_q, araddr_q;
    bit [3:0]  wstrb_q;
    aw_done = 0;
    w_done = 0;
    rd_done = 0;
    forever begin
      @(vif.mon_cb);
      if (!vif.rst_n) begin
        aw_done = 0;
        w_done = 0;
        rd_done = 0;
      end else begin
        if (vif.mon_cb.awvalid && vif.mon_cb.awready) begin
          awaddr_q = vif.mon_cb.awaddr;
          aw_done = 1;
        end
        if (vif.mon_cb.wvalid && vif.mon_cb.wready) begin
          wdata_q = vif.mon_cb.wdata;
          wstrb_q = vif.mon_cb.wstrb;
          w_done = 1;
        end
        if (vif.mon_cb.bvalid && vif.mon_cb.bready && aw_done && w_done) begin
          tr = bus_txn::type_id::create("tr");
          tr.write  = 1;
          tr.addr   = awaddr_q;
          tr.data   = wdata_q;
          tr.wstrb  = wstrb_q;
          tr.slverr = (vif.mon_cb.bresp != 2'b00);
          ap.write(tr);
          aw_done = 0;
          w_done = 0;
        end
        if (vif.mon_cb.arvalid && vif.mon_cb.arready) begin
          araddr_q = vif.mon_cb.araddr;
          rd_done = 1;
        end
        if (vif.mon_cb.rvalid && vif.mon_cb.rready && rd_done) begin
          tr = bus_txn::type_id::create("tr");
          tr.write  = 0;
          tr.addr   = araddr_q;
          tr.rdata  = vif.mon_cb.rdata;
          tr.slverr = (vif.mon_cb.rresp != 2'b00);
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
