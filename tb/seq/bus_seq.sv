class bus_seq extends uvm_sequence #(bus_txn);
  `uvm_object_utils(bus_seq)
  function new(string name = "bus_seq");
    super.new(name);
  endfunction
  task body();
  endtask

  task write_reg(bit [31:0] addr, bit [31:0] data, bit [3:0] strb = 4'hF);
    bus_txn tr = bus_txn::type_id::create("tr");
    start_item(tr);
    tr.write = 1;
    tr.addr  = addr;
    tr.data  = data;
    tr.wstrb = strb;
    tr.aw_delay = 0;
    tr.w_delay = 0;
    tr.resp_delay = 0;
    finish_item(tr);
  endtask

  task read_reg(bit [31:0] addr, output bit [31:0] data, output bit slverr);
    bus_txn tr = bus_txn::type_id::create("tr");
    start_item(tr);
    tr.write = 0;
    tr.addr  = addr;
    tr.data  = 0;
    tr.wstrb = 4'hF;
    tr.aw_delay = 0;
    tr.w_delay = 0;
    tr.resp_delay = 0;
    finish_item(tr);
    data   = tr.rdata;
    slverr = tr.slverr;
  endtask
endclass

class rand_bus_seq extends uvm_sequence #(bus_txn);
  `uvm_object_utils(rand_bus_seq)
  rand int unsigned n_txn;
  periph_e periph;
  constraint c_n { n_txn inside {[40:60]}; }
  function new(string name = "rand_bus_seq");
    super.new(name);
  endfunction

  task body();
    bus_txn tr;
    repeat (n_txn) begin
      tr = bus_txn::type_id::create("tr");
      start_item(tr);
      tr.periph_hint = periph;
      if (!tr.randomize() with {
        wstrb dist {4'hF := 7, [4'h1:4'hE] := 3};
      }) `uvm_fatal("SEQ", "randomize failed")
      finish_item(tr);
    end
  endtask
endclass

class side_seq extends uvm_sequence #(side_txn);
  `uvm_object_utils(side_seq)
  bit [7:0] gpio_in;
  bit       uart_rx;
  function new(string name = "side_seq");
    super.new(name);
    uart_rx = 1;
  endfunction
  task body();
    side_txn tr = side_txn::type_id::create("tr");
    start_item(tr);
    tr.gpio_in = gpio_in;
    tr.uart_rx = uart_rx;
    finish_item(tr);
  endtask
endclass

class soc_irq_vseq extends uvm_sequence;
  `uvm_object_utils(soc_irq_vseq)
  `uvm_declare_p_sequencer(chip_vseqr)
  function new(string name = "soc_irq_vseq");
    super.new(name);
  endfunction
  task body();
    bus_seq  bseq;
    side_seq sseq;
    bit [31:0] data;
    bit err;
    bseq = bus_seq::type_id::create("bseq");
    sseq = side_seq::type_id::create("sseq");
    sseq.gpio_in = 8'h00;
    sseq.start(p_sequencer.side_sqr);
    bseq.start(p_sequencer.bus_sqr);
    bseq.write_reg(32'h000C, 32'hFF);
    bseq.write_reg(32'h0010, 32'hFF);
    sseq.gpio_in = 8'hA5;
    sseq.start(p_sequencer.side_sqr);
    #40;
    bseq.read_reg(32'h0010, data, err);
    bseq.write_reg(32'h0010, 32'hFF);
  endtask
endclass
