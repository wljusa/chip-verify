`uvm_analysis_imp_decl(_irq)
`uvm_analysis_imp_decl(_apb)

class chip_scoreboard extends uvm_component;
  `uvm_component_utils(chip_scoreboard)
  uvm_analysis_imp #(bus_txn, chip_scoreboard) imp;
  uvm_analysis_imp_irq #(irq_txn, chip_scoreboard) irq_imp;
  uvm_analysis_imp_apb #(bus_txn, chip_scoreboard) apb_imp;
  virtual side_if side_vif;
  int unsigned checks;
  int unsigned errors;
  periph_e periph;
  bit check_irq;
  bit prev_exp_gpio, prev_exp_timer, prev_exp_uart;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    imp = new("imp", this);
    irq_imp = new("irq_imp", this);
    apb_imp = new("apb_imp", this);
    check_irq = 1;
  endfunction

  function bit is_apb_periph(bit [31:0] addr);
    return (addr[31:16] == 16'h0) && (addr[15:12] <= 4'h2);
  endfunction

  function void write(bus_txn tr);
    // At SoC, GPIO/Timer/UART state is updated when the APB transfer completes.
    check_bus(tr, !(periph == PERIPH_SOC && is_apb_periph(tr.addr)));
  endfunction

  function void write_apb(bus_txn tr);
    bit [31:0] addr;
    if (periph != PERIPH_SOC) return;
    addr = tr.addr;
    `uvm_info("SCB_APB", $sformatf("apb addr=0x%0h write=%0d slverr=%0d",
                                   addr, tr.write, tr.slverr), UVM_HIGH)
    if (tr.write) begin
      if (!tr.slverr) ref_write_strb(addr, tr.data, 4'hF);
    end else if (!tr.slverr) begin
      void'(ref_read(addr));
      if (addr[15:12] == 4'h2 && addr[7:0] == 8'h04)
        ref_uart_consume();
    end
  endfunction

  function void write_irq(irq_txn tr);
    if (!check_irq) return;
    checks++;
    if (periph == PERIPH_GPIO || periph == PERIPH_SOC) begin
      bit exp_gpio;
      exp_gpio = ref_irq_gpio()[0];
      if (tr.irq_gpio !== exp_gpio && tr.irq_gpio !== prev_exp_gpio) begin
        errors++;
        `uvm_error("SCB", $sformatf("irq_gpio=%0d expect=%0d", tr.irq_gpio, exp_gpio))
      end
      prev_exp_gpio = exp_gpio;
    end
    if (periph == PERIPH_TIMER || periph == PERIPH_SOC) begin
      bit exp_timer;
      exp_timer = ref_irq_timer()[0];
      if (tr.irq_timer !== exp_timer && tr.irq_timer !== prev_exp_timer) begin
        errors++;
        `uvm_error("SCB", $sformatf("irq_timer=%0d expect=%0d", tr.irq_timer, exp_timer))
      end
      prev_exp_timer = exp_timer;
    end
    if (periph == PERIPH_UART || periph == PERIPH_SOC) begin
      bit exp_uart;
      exp_uart = ref_irq_uart()[0];
      if (tr.irq_uart !== exp_uart && tr.irq_uart !== prev_exp_uart) begin
        errors++;
        `uvm_error("SCB", $sformatf("irq_uart=%0d expect=%0d", tr.irq_uart, exp_uart))
      end
      prev_exp_uart = exp_uart;
    end
  endfunction

  function void check_bus(bus_txn tr, bit update_model);
    bit expect_err;
    int unsigned exp;
    expect_err = tr.write ? !ref_write_ok(tr.addr) : !ref_addr_ok(tr.addr);
    checks++;
    if (tr.slverr != expect_err) begin
      errors++;
      `uvm_error("SCB", $sformatf("addr=0x%0h write=%0d slverr=%0d expect_err=%0d",
                                  tr.addr, tr.write, tr.slverr, expect_err))
    end
    if (tr.write) begin
      if (!tr.slverr && update_model) ref_write_strb(tr.addr, tr.data, tr.wstrb);
    end else if (!tr.slverr) begin
      exp = ref_read(tr.addr);
      if (tr.rdata !== exp) begin
        errors++;
        `uvm_error("SCB", $sformatf("rdata mismatch addr=0x%0h got=0x%0h exp=0x%0h",
                                    tr.addr, tr.rdata, exp))
      end
      if (update_model && tr.addr[7:0] == 8'h04 &&
          (periph == PERIPH_UART || (periph == PERIPH_SOC && tr.addr[15:12] == 4'h2)))
        ref_uart_consume();
    end
  endfunction

  function void report_phase(uvm_phase phase);
    `uvm_info("SCB", $sformatf("checks=%0d errors=%0d", checks, errors), UVM_LOW)
  endfunction
endclass
