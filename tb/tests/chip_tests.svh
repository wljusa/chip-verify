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
    ref_set_uart_rx(1);
  endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    #100;
    phase.drop_objection(this);
  endtask

  function uvm_sequencer #(bus_txn) sqr();
    return env.vseqr.bus_sqr;
  endfunction

  task wait_reset_done();
    wait (cfg.side_vif.rst_n === 1'b1);
    repeat (2) @(posedge cfg.side_vif.clk);
  endtask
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
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h00, 32'hA5);
    seq.write_reg(32'h08, 32'hFF);
    seq.read_reg(32'h00, data, err);
    seq.read_reg(32'h08, data, err);
    seq.read_reg(32'h04, data, err);
    if (cfg.side_vif.gpio_out !== 8'hA5)
      `uvm_error("TEST", "gpio_out mismatch")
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
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h20, data, err);
    seq.write_reg(32'h24, 32'h1);
    phase.drop_objection(this);
  endtask
endclass

class gpio_irq_test extends chip_base_test;
  `uvm_component_utils(gpio_irq_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    side_seq sseq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    sseq = side_seq::type_id::create("sseq");
    seq.start(sqr());
    sseq.gpio_in = 8'h00;
    sseq.start(env.side.sqr);
    seq.write_reg(32'h10, 32'hFF);
    seq.write_reg(32'h0C, 32'hFF);
    sseq.gpio_in = 8'h3C;
    sseq.start(env.side.sqr);
    repeat (4) @(posedge cfg.side_vif.clk);
    seq.read_reg(32'h10, data, err);
    if (!cfg.side_vif.irq_gpio)
      `uvm_error("TEST", "gpio irq not asserted")
    seq.write_reg(32'h10, 32'hFF);
    repeat (2) @(posedge cfg.side_vif.clk);
    if (cfg.side_vif.irq_gpio)
      `uvm_error("TEST", "gpio irq not cleared")
    phase.drop_objection(this);
  endtask
endclass

class gpio_reset_test extends chip_base_test;
  `uvm_component_utils(gpio_reset_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    uvm_status_e status;
    uvm_reg_data_t data;
    phase.raise_objection(this);
    wait_reset_done();
    env.ral.data_out.read(status, data);
    if (data[7:0] !== 8'h00)
      `uvm_error("TEST", "gpio DATA_OUT reset value mismatch")
    env.ral.dir.write(status, 32'hA5);
    env.ral.dir.read(status, data);
    if (data[7:0] !== 8'hA5)
      `uvm_error("TEST", "gpio DIR bit-bash write/read mismatch")
    env.ral.dir.write(status, 32'h5A);
    env.ral.dir.read(status, data);
    if (data[7:0] !== 8'h5A)
      `uvm_error("TEST", "gpio DIR inverted bit-bash mismatch")
    env.ral.irq_en.write(status, 32'h0F);
    env.ral.irq_en.read(status, data);
    if (data[7:0] !== 8'h0F)
      `uvm_error("TEST", "gpio IRQ_EN bit-bash mismatch")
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
    int i;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h04, 32'h4);
    seq.write_reg(32'h00, 32'h3);
    for (i = 0; i < 20; i++) begin
      @(posedge cfg.side_vif.clk);
      if (cfg.side_vif.irq_timer) break;
    end
    seq.read_reg(32'h0C, data, err);
    if (data[0] !== 1'b1)
      `uvm_error("TEST", "timer IRQ_STAT not set")
    if (!cfg.side_vif.irq_timer)
      `uvm_error("TEST", "timer irq pin not asserted")
    seq.write_reg(32'h0C, 32'h1);
    repeat (2) @(posedge cfg.side_vif.clk);
    seq.read_reg(32'h0C, data, err);
    if (data[0] !== 1'b0)
      `uvm_error("TEST", "timer IRQ_STAT not cleared")
    phase.drop_objection(this);
  endtask
endclass

class timer_reset_test extends chip_base_test;
  `uvm_component_utils(timer_reset_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h00, data, err);
    seq.read_reg(32'h04, data, err);
    seq.read_reg(32'h08, data, err);
    seq.read_reg(32'h0C, data, err);
    phase.drop_objection(this);
  endtask
endclass

class timer_bug_test extends timer_irq_test;
  `uvm_component_utils(timer_bug_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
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
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h0C, 32'h3);
    seq.write_reg(32'h00, 32'h5A);
    #200;
    seq.read_reg(32'h08, data, err);
    seq.read_reg(32'h04, data, err);
    seq.read_reg(32'h0C, data, err);
    phase.drop_objection(this);
  endtask
endclass

class uart_irq_test extends chip_base_test;
  `uvm_component_utils(uart_irq_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h0C, 32'h3);
    seq.write_reg(32'h00, 32'h96);
    #200;
    if (!cfg.side_vif.irq_uart)
      `uvm_error("TEST", "uart irq not asserted")
    seq.read_reg(32'h04, data, err);
    repeat (2) @(posedge cfg.side_vif.clk);
    if (cfg.side_vif.irq_uart)
      `uvm_error("TEST", "uart irq not cleared")
    phase.drop_objection(this);
  endtask
endclass

class uart_reset_test extends chip_base_test;
  `uvm_component_utils(uart_reset_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h08, data, err);
    seq.read_reg(32'h0C, data, err);
    phase.drop_objection(this);
  endtask
endclass

class ddr_rw_test extends chip_base_test;
  `uvm_component_utils(ddr_rw_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h0000_3000, data, err);
    seq.write_reg(32'h8000_0000, 32'hA5A5_5A5A);
    seq.read_reg(32'h8000_0000, data, err);
    seq.write_reg(32'h8000_0004, 32'h1122_3344, 4'h3);
    seq.read_reg(32'h8000_0004, data, err);
    phase.drop_objection(this);
  endtask
endclass

class ddr_bank_test extends chip_base_test;
  `uvm_component_utils(ddr_bank_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h8000_0000, 32'h1111_1111);
    seq.write_reg(32'h8000_1000, 32'h2222_2222);
    seq.write_reg(32'h8000_0100, 32'h3333_3333);
    seq.read_reg(32'h8000_0000, data, err);
    seq.read_reg(32'h8000_1000, data, err);
    seq.read_reg(32'h8000_0100, data, err);
    phase.drop_objection(this);
  endtask
endclass

class ddr_timing_bug_test extends ddr_rw_test;
  `uvm_component_utils(ddr_timing_bug_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass

class pcie_cfg_test extends chip_base_test;
  `uvm_component_utils(pcie_cfg_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h0000_4000, data, err);
    seq.write_reg(32'h0000_4004, 32'h2);
    seq.read_reg(32'h0000_4004, data, err);
    seq.read_reg(32'h0000_4008, data, err);
    seq.write_reg(32'h0000_5004, 32'h0);
    seq.write_reg(32'h0000_5000, 32'h100);
    seq.read_reg(32'h0000_500C, data, err);
    seq.read_reg(32'h0000_5010, data, err);
    seq.write_reg(32'h0000_5004, 32'h4);
    seq.write_reg(32'h0000_5008, 32'h2);
    seq.write_reg(32'h0000_5000, 32'h101);
    seq.read_reg(32'h0000_4004, data, err);
    seq.read_reg(32'h0000_5010, data, err);
    phase.drop_objection(this);
  endtask
endclass

class pcie_mem_test extends chip_base_test;
  `uvm_component_utils(pcie_mem_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h0000_4004, 32'h2);
    seq.write_reg(32'h9000_0000, 32'hCAFEBABE);
    seq.read_reg(32'h9000_0000, data, err);
    seq.write_reg(32'h0000_5004, 32'h4);
    seq.write_reg(32'h0000_5008, 32'h55AA_00FF);
    seq.write_reg(32'h0000_5000, 32'h103);
    seq.write_reg(32'h0000_5000, 32'h102);
    seq.read_reg(32'h0000_500C, data, err);
    phase.drop_objection(this);
  endtask
endclass

class pcie_illegal_test extends chip_base_test;
  `uvm_component_utils(pcie_illegal_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h9000_0000, data, err);
    seq.write_reg(32'h0000_5000, 32'h10F);
    seq.read_reg(32'h0000_5010, data, err);
    seq.read_reg(32'h0000_4010, data, err);
    phase.drop_objection(this);
  endtask
endclass

class pcie_id_bug_test extends pcie_cfg_test;
  `uvm_component_utils(pcie_id_bug_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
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
    wait_reset_done();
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
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h6000, data, err);
    seq.write_reg(32'h7000, 32'h1);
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
    rand_bus_seq seq;
    phase.raise_objection(this);
    wait_reset_done();
    seq = rand_bus_seq::type_id::create("seq");
    seq.periph = PERIPH_SOC;
    void'(seq.randomize());
    seq.start(sqr());
    phase.drop_objection(this);
  endtask
endclass

class soc_irq_test extends chip_base_test;
  `uvm_component_utils(soc_irq_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    soc_irq_vseq vseq;
    phase.raise_objection(this);
    wait_reset_done();
    vseq = soc_irq_vseq::type_id::create("vseq");
    vseq.start(env.vseqr);
    phase.drop_objection(this);
  endtask
endclass

class reset_values_test extends chip_base_test;
  `uvm_component_utils(reset_values_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    uvm_status_e status;
    uvm_reg_data_t rdata;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    env.ral.data_out.read(status, rdata);
    if (rdata[7:0] !== 8'h00)
      `uvm_error("TEST", "GPIO DATA_OUT reset mismatch")
    env.ral.timer_ctrl.read(status, rdata);
    env.ral.uart_status.read(status, rdata);
    if (rdata[0] !== 1'b1)
      `uvm_error("TEST", "UART STATUS reset mismatch")
    env.ral.ddr_timing.read(status, rdata);
    seq.read_reg(32'h3000, data, err);
    if (err || data[11:0] !== 12'h633)
      `uvm_error("TEST", $sformatf("DDR TIMING reset mismatch data=0x%0h err=%0d", data, err))
    env.ral.pcie_id.read(status, rdata);
    if (rdata !== 32'h5678_1234)
      `uvm_error("TEST", "PCIe ID reset mismatch")
    env.ral.pcie_bar0.read(status, rdata);
    if (rdata !== 32'h9000_0000)
      `uvm_error("TEST", "PCIe BAR0 reset mismatch")
    seq.read_reg(32'h1000, data, err);
    seq.read_reg(32'h2008, data, err);
    seq.read_reg(32'h3000, data, err);
    seq.read_reg(32'h4000, data, err);
    seq.read_reg(32'h4008, data, err);
    phase.drop_objection(this);
  endtask
endclass

class soc_ddr_test extends chip_base_test;
  `uvm_component_utils(soc_ddr_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.write_reg(32'h8000_0020, 32'h1234_5678);
    seq.read_reg(32'h8000_0020, data, err);
    seq.read_reg(32'h0000_3000, data, err);
    phase.drop_objection(this);
  endtask
endclass

class soc_pcie_test extends chip_base_test;
  `uvm_component_utils(soc_pcie_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
  task run_phase(uvm_phase phase);
    bus_seq seq;
    bit [31:0] data;
    bit err;
    phase.raise_objection(this);
    wait_reset_done();
    seq = bus_seq::type_id::create("seq");
    seq.start(sqr());
    seq.read_reg(32'h0000_4000, data, err);
    seq.write_reg(32'h0000_4004, 32'h2);
    seq.write_reg(32'h9000_0010, 32'h0BAD_F00D);
    seq.read_reg(32'h9000_0010, data, err);
    phase.drop_objection(this);
  endtask
endclass

class gpio_bug_test extends gpio_smoke_test;
  `uvm_component_utils(gpio_bug_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass
