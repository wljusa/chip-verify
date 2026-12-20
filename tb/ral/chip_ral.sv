class chip_rw_reg extends uvm_reg;
  rand uvm_reg_field data;
  int unsigned nbits;
  uvm_reg_data_t reset_val;
  string access;
  `uvm_object_utils(chip_rw_reg)
  function new(string name = "chip_rw_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
    nbits = 32;
    reset_val = 0;
    access = "RW";
  endfunction
  virtual function void build();
    data = uvm_reg_field::type_id::create("data");
    data.configure(this, nbits, 0, access, 0, reset_val, 1, 1, 0);
  endfunction
endclass

class gpio_reg_block extends uvm_reg_block;
  rand chip_rw_reg data_out;
  rand chip_rw_reg data_in;
  rand chip_rw_reg dir;
  rand chip_rw_reg irq_en;
  rand chip_rw_reg irq_stat;
  rand chip_rw_reg timer_ctrl;
  rand chip_rw_reg timer_load;
  rand chip_rw_reg timer_count;
  rand chip_rw_reg timer_irq;
  rand chip_rw_reg uart_rxdata;
  rand chip_rw_reg uart_status;
  rand chip_rw_reg uart_ctrl;
  rand chip_rw_reg ddr_timing;
  rand chip_rw_reg ddr_status;
  rand chip_rw_reg pcie_id;
  rand chip_rw_reg pcie_cmd;
  rand chip_rw_reg pcie_bar0;
  `uvm_object_utils(gpio_reg_block)
  function new(string name = "gpio_reg_block");
    super.new(name, UVM_NO_COVERAGE);
  endfunction

  function chip_rw_reg make_reg(string name, int unsigned nbits,
                                uvm_reg_data_t reset_val, string access);
    chip_rw_reg rg;
    rg = chip_rw_reg::type_id::create(name);
    rg.nbits = nbits;
    rg.reset_val = reset_val;
    rg.access = access;
    rg.build();
    rg.configure(this);
    return rg;
  endfunction

  virtual function void build();
    default_map = create_map("map", 0, 4, UVM_LITTLE_ENDIAN);
    data_out    = make_reg("data_out", 8, 0, "RW");
    data_in     = make_reg("data_in", 8, 0, "RO");
    dir         = make_reg("dir", 8, 0, "RW");
    irq_en      = make_reg("irq_en", 8, 0, "RW");
    irq_stat    = make_reg("irq_stat", 8, 0, "W1C");
    timer_ctrl  = make_reg("timer_ctrl", 2, 0, "RW");
    timer_load  = make_reg("timer_load", 32, 0, "RW");
    timer_count = make_reg("timer_count", 32, 0, "RO");
    timer_irq   = make_reg("timer_irq", 1, 0, "W1C");
    uart_rxdata = make_reg("uart_rxdata", 8, 0, "RO");
    uart_status = make_reg("uart_status", 2, 1, "RO");
    uart_ctrl   = make_reg("uart_ctrl", 2, 0, "RW");
    ddr_timing  = make_reg("ddr_timing", 12, 12'h633, "RO");
    ddr_status  = make_reg("ddr_status", 1, 0, "RO");
    pcie_id     = make_reg("pcie_id", 32, 32'h5678_1234, "RO");
    pcie_cmd    = make_reg("pcie_cmd", 2, 0, "RW");
    pcie_bar0   = make_reg("pcie_bar0", 32, 32'h9000_0000, "RW");
    default_map.add_reg(data_out,    32'h0000, "RW");
    default_map.add_reg(data_in,     32'h0004, "RO");
    default_map.add_reg(dir,         32'h0008, "RW");
    default_map.add_reg(irq_en,      32'h000C, "RW");
    default_map.add_reg(irq_stat,    32'h0010, "RW");
    default_map.add_reg(timer_ctrl,  32'h1000, "RW");
    default_map.add_reg(timer_load,  32'h1004, "RW");
    default_map.add_reg(timer_count, 32'h1008, "RO");
    default_map.add_reg(timer_irq,   32'h100C, "RW");
    default_map.add_reg(uart_rxdata, 32'h2004, "RO");
    default_map.add_reg(uart_status, 32'h2008, "RO");
    default_map.add_reg(uart_ctrl,   32'h200C, "RW");
    default_map.add_reg(ddr_timing,  32'h3000, "RO");
    default_map.add_reg(ddr_status,  32'h3004, "RO");
    default_map.add_reg(pcie_id,     32'h4000, "RO");
    default_map.add_reg(pcie_cmd,    32'h4004, "RW");
    default_map.add_reg(pcie_bar0,   32'h4008, "RW");
  endfunction
endclass

class chip_reg_adapter extends uvm_reg_adapter;
  `uvm_object_utils(chip_reg_adapter)
  function new(string name = "chip_reg_adapter");
    super.new(name);
    supports_byte_enable = 0;
    provides_responses = 0;
  endfunction
  virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    bus_txn tr = bus_txn::type_id::create("tr");
    tr.write = (rw.kind == UVM_WRITE);
    tr.addr  = rw.addr;
    tr.data  = rw.data;
    tr.wstrb = 4'hF;
    tr.aw_delay = 0;
    tr.w_delay = 0;
    tr.resp_delay = 0;
    return tr;
  endfunction
  virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    bus_txn tr;
    if (!$cast(tr, bus_item))
      `uvm_fatal("RAL", "bus_item is not bus_txn")
    rw.kind   = tr.write ? UVM_WRITE : UVM_READ;
    rw.addr   = tr.addr;
    rw.data   = tr.write ? tr.data : tr.rdata;
    rw.status = tr.slverr ? UVM_NOT_OK : UVM_IS_OK;
  endfunction
endclass
