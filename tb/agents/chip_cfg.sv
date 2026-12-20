class chip_cfg extends uvm_object;
  bus_e    bus;
  periph_e periph;
  virtual apb_if  apb_vif;
  virtual apb_if  apb_sys_vif;
  virtual axil_if axil_vif;
  virtual side_if side_vif;
  `uvm_object_utils(chip_cfg)
  function new(string name = "chip_cfg");
    super.new(name);
  endfunction
endclass
