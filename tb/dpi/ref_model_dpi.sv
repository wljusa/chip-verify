package ref_model_dpi;
  import "DPI-C" function void         ref_reset();
  import "DPI-C" function void         ref_set_mode(input int mode);
  import "DPI-C" function void         ref_set_gpio_in(input int unsigned value);
  import "DPI-C" function void         ref_write(input int unsigned addr, input int unsigned data);
  import "DPI-C" function int unsigned ref_read(input int unsigned addr);
  import "DPI-C" function int          ref_addr_ok(input int unsigned addr);
endpackage
