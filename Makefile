SHELL    := /bin/bash
SIM      ?= verilator
TEST     ?= soc_smoke
DUT      ?=
BUG      ?=
SEED     ?= 1
JOBS     ?= 8
COV      ?= 1

ROOT     := $(abspath .)
UVM_HOME ?= $(ROOT)/third_party/uvm/src
BUILD    := $(ROOT)/sim_build
LOGDIR   := $(ROOT)/logs

GPIO_TESTS  := gpio_smoke gpio_illegal gpio_irq gpio_reset gpio_bug
TIMER_TESTS := timer_irq timer_reset timer_bug
UART_TESTS  := uart_loopback uart_irq uart_reset
DDR_TESTS   := ddr_rw ddr_bank ddr_timing_bug
PCIE_TESTS  := pcie_cfg pcie_mem pcie_illegal pcie_id_bug

ifneq ($(filter $(TEST),$(GPIO_TESTS)),)
  DUT := gpio
else ifneq ($(filter $(TEST),$(TIMER_TESTS)),)
  DUT := timer
else ifneq ($(filter $(TEST),$(UART_TESTS)),)
  DUT := uart
else ifneq ($(filter $(TEST),$(DDR_TESTS)),)
  DUT := ddr
else ifneq ($(filter $(TEST),$(PCIE_TESTS)),)
  DUT := pcie
else
  DUT := soc
endif

ifeq ($(DUT),soc)
  DUT_DEFINE := +define+DUT_SOC
else ifeq ($(DUT),timer)
  DUT_DEFINE := +define+DUT_TIMER
else ifeq ($(DUT),uart)
  DUT_DEFINE := +define+DUT_UART
else ifeq ($(DUT),ddr)
  DUT_DEFINE := +define+DUT_DDR
else ifeq ($(DUT),pcie)
  DUT_DEFINE := +define+DUT_PCIE
else
  DUT_DEFINE := +define+DUT_GPIO
endif

BUG_DEFINE :=
ifneq ($(BUG),)
  BUG_DEFINE := +define+$(BUG)
endif

RTL := rtl/apb_gpio.v rtl/apb_timer.v rtl/apb_uart.v rtl/axil_to_apb.v \
       rtl/axil_default_slave.v rtl/axil_xbar.v rtl/ddr_lite.v rtl/pcie_ep_lite.v \
       rtl/soc_subsystem.v
TB  := tb/apb_if.sv tb/axil_if.sv tb/side_if.sv tb/sva/apb_sva.sv tb/sva/axil_sva.sv \
       tb/sva/ddr_sva.sv tb/dpi/ref_model_dpi.sv tb/chip_verify_pkg.sv tb/tb_top.sv
TB_DEPS := tb/agents/bus_txn.sv tb/agents/chip_cfg.sv tb/agents/apb_agent.sv \
           tb/agents/axil_agent.sv tb/agents/side_irq.sv tb/env/chip_scoreboard.sv \
           tb/env/chip_coverage.sv tb/env/chip_env.sv tb/ral/chip_ral.sv \
           tb/seq/bus_seq.sv tb/tests/chip_tests.svh tb/dpi/ref_model.c tb/dpi/ref_model.h

MDIR := $(BUILD)/$(DUT)_$(BUG)
COVFILE := $(LOGDIR)/$(TEST)_$(BUG).dat

INCDIRS := +incdir+$(UVM_HOME) +incdir+$(ROOT)/tb +incdir+$(ROOT)/tb/agents \
           +incdir+$(ROOT)/tb/env +incdir+$(ROOT)/tb/seq +incdir+$(ROOT)/tb/ral \
           +incdir+$(ROOT)/tb/tests

VFLAGS := --binary --timing --assert -Wno-fatal --top-module tb_top -j $(JOBS) \
          -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-SYMRSVDWORD -Wno-CASTCONST \
          -Wno-IMPLICITSTATIC -Wno-UNUSEDSIGNAL -Wno-UNUSEDPARAM -Wno-VARHIDDEN \
          -Wno-TIMESCALEMOD -Wno-DECLFILENAME -Wno-PINCONNECTEMPTY \
          $(INCDIRS) +define+UVM_NO_DPI $(DUT_DEFINE) $(BUG_DEFINE) \
          -CFLAGS "-I$(ROOT)/tb/dpi" $(ROOT)/tb/dpi/ref_model.c

ifeq ($(COV),1)
  VFLAGS += --coverage
endif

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

build: setup dirs $(RTL) $(TB) $(TB_DEPS)
ifeq ($(SIM),verilator)
	MAKEFLAGS=-j$(JOBS) verilator $(VFLAGS) $(UVM_HOME)/uvm_pkg.sv $(RTL) $(TB) \
	  --Mdir $(MDIR) -o simx
else ifeq ($(SIM),vcs)
	vcs -full64 -sverilog -ntb_opts uvm-1.2 -timescale=1ns/1ps \
	  $(DUT_DEFINE) $(BUG_DEFINE) $(INCDIRS) \
	  -CFLAGS "-I$(ROOT)/tb/dpi" $(RTL) $(TB) tb/dpi/ref_model.c -o $(BUILD)/simv_$(TEST)
else ifeq ($(SIM),xcelium)
	xrun -64bit -uvm -sv -timescale 1ns/1ps \
	  $(DUT_DEFINE) $(BUG_DEFINE) $(INCDIRS) \
	  -I$(ROOT)/tb/dpi $(RTL) $(TB) tb/dpi/ref_model.c
else ifeq ($(SIM),questa)
	vlib $(BUILD)/work_$(TEST); \
	vlog -sv $(DUT_DEFINE) $(BUG_DEFINE) $(INCDIRS) $(RTL) $(TB); \
	vlog -ccflags "-I$(ROOT)/tb/dpi" tb/dpi/ref_model.c
else
	$(error unknown SIM=$(SIM))
endif

run: build
	@mkdir -p $(LOGDIR)
ifeq ($(SIM),verilator)
	set -o pipefail; $(MDIR)/simx +UVM_TESTNAME=$(TEST)_test +ntb_random_seed=$(SEED) \
	  +verilator+coverage+file+$(COVFILE) \
	  | tee $(LOGDIR)/$(TEST)_$(BUG).log
else ifeq ($(SIM),vcs)
	$(BUILD)/simv_$(TEST) +UVM_TESTNAME=$(TEST)_test +ntb_random_seed=$(SEED) \
	  | tee $(LOGDIR)/$(TEST)_$(BUG).log
else ifeq ($(SIM),xcelium)
	xrun -R +UVM_TESTNAME=$(TEST)_test +ntb_random_seed=$(SEED) \
	  | tee $(LOGDIR)/$(TEST)_$(BUG).log
else ifeq ($(SIM),questa)
	vsim -c tb_top -sv_lib $(BUILD)/work_$(TEST)/ref_model -do "run -all; quit" \
	  +UVM_TESTNAME=$(TEST)_test +ntb_random_seed=$(SEED) \
	  | tee $(LOGDIR)/$(TEST)_$(BUG).log
endif

sim: run

clean:
	rm -rf $(BUILD) $(LOGDIR) coverage.txt coverage.dat obj_dir
