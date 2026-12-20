class chip_vseqr extends uvm_sequencer;
  `uvm_component_utils(chip_vseqr)
  uvm_sequencer #(bus_txn) bus_sqr;
  side_sequencer           side_sqr;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass

class chip_env extends uvm_env;
  `uvm_component_utils(chip_env)
  chip_cfg        cfg;
  apb_agent       apb;
  soc_apb_monitor apb_sys_mon;
  axil_agent      axil;
  side_agent      side;
  irq_monitor     irq_mon;
  chip_scoreboard scb;
  chip_coverage   cov;
  chip_vseqr      vseqr;
  gpio_reg_block  ral;
  chip_reg_adapter adapter;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(chip_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "chip_cfg not set")
    scb = chip_scoreboard::type_id::create("scb", this);
    cov = chip_coverage::type_id::create("cov", this);
    irq_mon = irq_monitor::type_id::create("irq_mon", this);
    side = side_agent::type_id::create("side", this);
    vseqr = chip_vseqr::type_id::create("vseqr", this);
    scb.periph = cfg.periph;
    scb.side_vif = cfg.side_vif;
    cov.periph = cfg.periph;
    cov.side_vif = cfg.side_vif;
    uvm_config_db#(virtual side_if)::set(this, "irq_mon", "side_vif", cfg.side_vif);
    uvm_config_db#(virtual side_if)::set(this, "side*", "side_vif", cfg.side_vif);
    if (cfg.bus == BUS_APB) begin
      uvm_config_db#(virtual apb_if)::set(this, "apb*", "apb_vif", cfg.apb_vif);
      apb = apb_agent::type_id::create("apb", this);
    end else begin
      uvm_config_db#(virtual axil_if)::set(this, "axil*", "axil_vif", cfg.axil_vif);
      axil = axil_agent::type_id::create("axil", this);
      if (cfg.periph == PERIPH_SOC) begin
        uvm_config_db#(virtual side_if)::set(this, "apb_sys_mon", "side_vif", cfg.side_vif);
        apb_sys_mon = soc_apb_monitor::type_id::create("apb_sys_mon", this);
      end
    end
    ral = gpio_reg_block::type_id::create("ral");
    ral.build();
    ral.lock_model();
    adapter = chip_reg_adapter::type_id::create("adapter");
  endfunction

  function void connect_phase(uvm_phase phase);
    if (cfg.bus == BUS_APB) begin
      apb.mon.ap.connect(scb.imp);
      apb.mon.ap.connect(cov.imp);
      vseqr.bus_sqr = apb.sqr;
      ral.default_map.set_sequencer(apb.sqr, adapter);
    end else begin
      axil.mon.ap.connect(scb.imp);
      axil.mon.ap.connect(cov.imp);
      vseqr.bus_sqr = axil.sqr;
      ral.default_map.set_sequencer(axil.sqr, adapter);
      if (cfg.periph == PERIPH_SOC)
        apb_sys_mon.ap.connect(scb.apb_imp);
    end
    irq_mon.ap.connect(scb.irq_imp);
    vseqr.side_sqr = side.sqr;
    ral.default_map.set_auto_predict(1);
  endfunction
endclass
