package ref_model_dpi;
  import "DPI-C" function void         ref_reset();
  import "DPI-C" function void         ref_set_mode(input int mode);
  import "DPI-C" function void         ref_set_gpio_in(input int unsigned value);
  import "DPI-C" function void         ref_set_uart_rx(input int unsigned value);
  import "DPI-C" function void         ref_tick(input int unsigned gpio_in, input int unsigned uart_rx);
  import "DPI-C" function void         ref_write(input int unsigned addr, input int unsigned data);
  import "DPI-C" function void         ref_write_strb(input int unsigned addr, input int unsigned data, input int unsigned strb);
  import "DPI-C" function int unsigned ref_read(input int unsigned addr);
  import "DPI-C" function int          ref_addr_ok(input int unsigned addr);
  import "DPI-C" function int          ref_write_ok(input int unsigned addr);
  import "DPI-C" function int          ref_irq_gpio();
  import "DPI-C" function int          ref_irq_timer();
  import "DPI-C" function int          ref_irq_uart();
  import "DPI-C" function void         ref_note_ddr_cmd(input int unsigned cmd, input int unsigned bank);
  import "DPI-C" function void         ref_note_pcie_tlp(input int unsigned typ, input int unsigned ur);
  import "DPI-C" function void         ref_uart_consume();
endpackage
