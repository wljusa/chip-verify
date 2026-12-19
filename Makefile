SHELL    := /bin/bash
SIM      ?= verilator
TEST     ?= soc_smoke
DUT      ?=
BUG      ?=
SEED     ?= 1
JOBS     ?= 8

ROOT     := $(abspath .)
UVM_HOME ?= $(ROOT)/third_party/uvm/src
BUILD    := $(ROOT)/sim_build
LOGDIR   := $(ROOT)/logs

ifeq ($(TEST),gpio_smoke)
  DUT := gpio
else ifeq ($(TEST),gpio_illegal)
  DUT := gpio
else ifeq ($(TEST),gpio_bug)
  DUT := gpio
else ifeq ($(TEST),timer_irq)
  DUT := timer
else ifeq ($(TEST),uart_loopback)
  DUT := uart
else
  DUT := soc
endif

ifeq ($(DUT),soc)
  DUT_DEFINE := +define+DUT_SOC
else ifeq ($(DUT),timer)
  DUT_DEFINE := +define+DUT_TIMER
else ifeq ($(DUT),uart)
  DUT_DEFINE := +define+DUT_UART
else
  DUT_DEFINE := +define+DUT_GPIO
endif

BUG_DEFINE :=
ifneq ($(BUG),)
  BUG_DEFINE := +define+$(BUG)
endif

RTL := rtl/apb_gpio.v rtl/apb_timer.v rtl/apb_uart.v rtl/axil_to_apb.v rtl/soc_subsystem.v
TB  := tb/apb_if.sv tb/axil_if.sv tb/sva/apb_sva.sv tb/sva/axil_sva.sv \
       tb/dpi/ref_model_dpi.sv tb/chip_verify_pkg.sv tb/tb_top.sv

MDIR := $(BUILD)/$(DUT)_$(BUG)

VFLAGS := --binary --timing --assert -Wno-fatal --top-module tb_top -j $(JOBS) \
          -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-SYMRSVDWORD -Wno-CASTCONST \
          -Wno-IMPLICITSTATIC -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM -Wno-VARHIDDEN \
          -Wno-TIMESCALEMOD -Wno-DECLFILENAME -Wno-PINCONNECTEMPTY \
          +incdir+$(UVM_HOME) +incdir+$(ROOT)/tb +incdir+$(ROOT)/tb/tests \
          +define+UVM_NO_DPI $(DUT_DEFINE) $(BUG_DEFINE) \
          -CFLAGS "-I$(ROOT)/tb/dpi" $(ROOT)/tb/dpi/ref_model.c

.PHONY: setup sim build run clean dirs

setup:
	@if [ ! -f "$(UVM_HOME)/uvm_pkg.sv" ]; then \
	  mkdir -p third_party; \
	  curl -L --fail -o /tmp/uvm-core.tar.gz \
	    https://github.com/accellera-official/uvm-core/archive/refs/tags/2020.3.1.tar.gz; \
	  tar -xzf /tmp/uvm-core.tar.gz -C /tmp; \
	  rm -rf third_party/uvm; \
	  mv /tmp/uvm-core-2020.3.1 third_party/uvm; \
	fi

dirs:
	@mkdir -p $(MDIR) $(LOGDIR)

build: setup dirs
ifeq ($(SIM),verilator)
	MAKEFLAGS=-j$(JOBS) verilator $(VFLAGS) $(UVM_HOME)/uvm_pkg.sv $(RTL) $(TB) \
	  --Mdir $(MDIR) -o simx
else ifeq ($(SIM),vcs)
	vcs -full64 -sverilog -ntb_opts uvm-1.2 -timescale=1ns/1ps \
	  $(DUT_DEFINE) $(BUG_DEFINE) +incdir+$(ROOT)/tb +incdir+$(ROOT)/tb/tests \
	  $(RTL) $(TB) tb/dpi/ref_model.c -o $(BUILD)/simv_$(TEST)
else ifeq ($(SIM),xcelium)
	xrun -64bit -uvm -sv -timescale 1ns/1ps \
	  $(DUT_DEFINE) $(BUG_DEFINE) +incdir+$(ROOT)/tb +incdir+$(ROOT)/tb/tests \
	  $(RTL) $(TB) tb/dpi/ref_model.c
else ifeq ($(SIM),questa)
	vlib $(BUILD)/work_$(TEST); \
	vlog -sv $(DUT_DEFINE) $(BUG_DEFINE) +incdir+$(ROOT)/tb +incdir+$(ROOT)/tb/tests \
	  $(RTL) $(TB); \
	vlog tb/dpi/ref_model.c
else
	$(error unknown SIM=$(SIM))
endif

run: build
	@mkdir -p $(LOGDIR)
ifeq ($(SIM),verilator)
	set -o pipefail; $(MDIR)/simx +UVM_TESTNAME=$(TEST)_test +ntb_random_seed=$(SEED) \
	  | tee $(LOGDIR)/$(TEST)_$(BUG).log
else ifeq ($(SIM),vcs)
	$(BUILD)/simv_$(TEST) +UVM_TESTNAME=$(TEST)_test +ntb_random_seed=$(SEED) \
	  | tee $(LOGDIR)/$(TEST)_$(BUG).log
else ifeq ($(SIM),xcelium)
	xrun -R +UVM_TESTNAME=$(TEST)_test | tee $(LOGDIR)/$(TEST)_$(BUG).log
else ifeq ($(SIM),questa)
	vsim -c -do "run -all; quit" +UVM_TESTNAME=$(TEST)_test | tee $(LOGDIR)/$(TEST)_$(BUG).log
endif

sim: run

clean:
	rm -rf $(BUILD) $(LOGDIR) coverage.txt obj_dir
