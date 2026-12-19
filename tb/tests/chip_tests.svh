class chip_base_test extends uvm_test;
  `uvm_component_utils(chip_base_test)
  chip_env env;
  chip_cfg cfg;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(chip_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "chip_cfg not set")
    uvm_config_db#(chip_cfg)::set(this, "env", "cfg", cfg);
    env = chip_env::type_id::create("env", this);
    ref_reset();
    ref_set_mode(cfg.periph);
    ref_set_gpio_in(32'h5A);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #100;
    phase.drop_objection(this);
  endtask

  function uvm_sequencer #(bus_txn) sqr();
    if (cfg.bus == BUS_APB) return env.apb.sqr;
    return env.axil.sqr;
  endfunction
endclass

class gpio_smoke_test extends chip_base_test;
  `uvm_component_utils(gpio_smoke_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h00, 32'hA5);
    seq.write_reg(32'h08, 32'hFF);
    seq.read_reg(32'h00, data, err);
    seq.read_reg(32'h08, data, err);
    seq.read_reg(32'h04, data, err);
    phase.drop_objection(this);
  endtask
endclass

class gpio_illegal_test extends chip_base_test;
  `uvm_component_utils(gpio_illegal_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h20, data, err);
    seq.write_reg(32'h24, 32'h1);
    phase.drop_objection(this);
  endtask
endclass

class timer_irq_test extends chip_base_test;
  `uvm_component_utils(timer_irq_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h04, 32'h4);
    seq.write_reg(32'h00, 32'h3);
    seq.read_reg(32'h04, data, err);
    #80;
    seq.read_reg(32'h0C, data, err);
    seq.write_reg(32'h0C, 32'h1);
    phase.drop_objection(this);
  endtask
endclass

class uart_loopback_test extends chip_base_test;
  `uvm_component_utils(uart_loopback_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h0C, 32'h3);
    seq.write_reg(32'h00, 32'h5A);
    #200;
    seq.read_reg(32'h04, data, err);
    seq.read_reg(32'h0C, data, err);
    phase.drop_objection(this);
  endtask
endclass

class soc_smoke_test extends chip_base_test;
  `uvm_component_utils(soc_smoke_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h0000, 32'h3C);
    seq.write_reg(32'h0008, 32'hFF);
    seq.read_reg(32'h0000, data, err);
    seq.write_reg(32'h1004, 32'h8);
    seq.read_reg(32'h1004, data, err);
    seq.write_reg(32'h200C, 32'h3);
    seq.read_reg(32'h200C, data, err);
    phase.drop_objection(this);
  endtask
endclass

class soc_illegal_test extends chip_base_test;
  `uvm_component_utils(soc_illegal_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h3000, data, err);
    seq.write_reg(32'h4000, 32'h1);
    seq.read_reg(32'h0020, data, err);
    phase.drop_objection(this);
  endtask
endclass

class soc_random_test extends chip_base_test;
  `uvm_component_utils(soc_random_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    int i;
    bit [31:0] addrs[9];
    phase.raise_objection(this);
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    addrs[0] = 32'h0000;
    addrs[1] = 32'h0008;
    addrs[2] = 32'h000C;
    addrs[3] = 32'h1000;
    addrs[4] = 32'h1004;
    addrs[5] = 32'h200C;
    addrs[6] = 32'h0020;
    addrs[7] = 32'h3000;
    addrs[8] = 32'h0004;
    for (i = 0; i < 30; i++) begin
      bit [31:0] addr;
      addr = addrs[$urandom_range(0, 8)];
      if ($urandom_range(0, 1))
        seq.write_reg(addr, $urandom);
      else
        seq.read_reg(addr, data, err);
    end
    phase.drop_objection(this);
  endtask
endclass

class gpio_bug_test extends gpio_smoke_test;
  `uvm_component_utils(gpio_bug_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass
