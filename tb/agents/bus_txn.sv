class bus_txn extends uvm_sequence_item;
  rand bit        write;
  rand bit [31:0] addr;
  rand bit [31:0] data;
  rand bit [3:0]  wstrb;
  rand int unsigned aw_delay;
  rand int unsigned w_delay;
  rand int unsigned resp_delay;
  rand bit        illegal;
  bit      [31:0] rdata;
  bit             slverr;
  int             wait_cycles;
  periph_e        periph_hint;

  constraint c_delay {
    aw_delay inside {[0:2]};
    w_delay inside {[0:2]};
    resp_delay inside {[0:2]};
  }
  constraint c_strb { wstrb != 4'h0; }
  constraint c_align { addr[1:0] == 2'b00; }
  constraint c_illegal_w { illegal dist {0 := 8, 1 := 2}; }
  constraint c_addr_range { addr[31:16] inside {16'h0000, 16'h8000, 16'h9000}; }

  function void post_randomize();
    bit [31:0] legal[$];
    bit [31:0] bad[$];
    case (periph_hint)
      PERIPH_GPIO: begin
        legal = '{32'h00, 32'h04, 32'h08, 32'h0C, 32'h10};
        bad = '{32'h20, 32'h24};
      end
      PERIPH_TIMER: begin
        legal = '{32'h00, 32'h04, 32'h0C};
        bad = '{32'h20, 32'h24};
      end
      PERIPH_UART: begin
        legal = '{32'h00, 32'h0C};
        bad = '{32'h20, 32'h24};
      end
      PERIPH_DDR: begin
        legal = '{32'h3000, 32'h3004, 32'h8000_0000, 32'h8000_0004, 32'h8000_1000};
        bad = '{32'h3010, 32'h6000};
      end
      PERIPH_PCIE: begin
        legal = '{32'h4000, 32'h4004, 32'h4008, 32'h5004, 32'h5008, 32'h500C, 32'h5010};
        bad = '{32'h4010, 32'h6000};
      end
      default: begin
        legal = '{32'h0000, 32'h0008, 32'h000C, 32'h0010,
                  32'h1000, 32'h1004, 32'h100C,
                  32'h2000, 32'h200C,
                  32'h3000, 32'h3004,
                  32'h8000_0000, 32'h8000_0004, 32'h8000_1000,
                  32'h4000, 32'h4004, 32'h4008};
        bad = '{32'h0020, 32'h6000, 32'h7000, 32'h4010};
      end
    endcase
    addr = illegal ? bad[$urandom_range(0, bad.size()-1)] :
                     legal[$urandom_range(0, legal.size()-1)];
  endfunction

  `uvm_object_utils_begin(bus_txn)
    `uvm_field_int(write, UVM_ALL_ON)
    `uvm_field_int(addr, UVM_ALL_ON)
    `uvm_field_int(data, UVM_ALL_ON)
    `uvm_field_int(wstrb, UVM_ALL_ON)
    `uvm_field_int(rdata, UVM_ALL_ON)
    `uvm_field_int(slverr, UVM_ALL_ON)
  `uvm_object_utils_end

  function new(string name = "bus_txn");
    super.new(name);
    wstrb = 4'hF;
    periph_hint = PERIPH_SOC;
  endfunction
endclass

class side_txn extends uvm_sequence_item;
  rand bit [7:0] gpio_in;
  rand bit       uart_rx;
  `uvm_object_utils_begin(side_txn)
    `uvm_field_int(gpio_in, UVM_ALL_ON)
    `uvm_field_int(uart_rx, UVM_ALL_ON)
  `uvm_object_utils_end
  function new(string name = "side_txn");
    super.new(name);
    uart_rx = 1;
  endfunction
endclass

class irq_txn extends uvm_sequence_item;
  bit irq_gpio;
  bit irq_timer;
  bit irq_uart;
  `uvm_object_utils(irq_txn)
  function new(string name = "irq_txn");
    super.new(name);
  endfunction
endclass
