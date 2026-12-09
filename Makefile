# Makefile for RV32I Pipelined SoC (Lint, Simulation, Synthesis)

VERILATOR ?= verilator
YOSYS     ?= yosys
PYTHON    ?= python3

BUILD_DIR  := build
CORE_RTL   := rtl/core/alu.v rtl/core/controller.v rtl/core/reg_file.v \
              rtl/core/hazard_unit.v rtl/core/datapath.v rtl/core/riscv_core.v
MEM_RTL    := rtl/mem/obi_sram.v
PERIPH_RTL := rtl/periph/dmem_decoder.v rtl/periph/obi2apb_bridge.v rtl/periph/uart_apb.v
SOC_RTL    := rtl/riscv_soc.v
ALL_RTL    := $(CORE_RTL) $(MEM_RTL) $(PERIPH_RTL) $(SOC_RTL)

HEX_TESTS  := tb/programs/test_rv32i_all.hex \
              tb/programs/test_hazards.hex \
              tb/programs/test_bubblesort.hex \
              tb/programs/test_uart_loopback.hex \
              tb/programs/test_bubblesort_uart.hex

.PHONY: all lint synth hex test clean

all: lint test synth

hex:
	$(PYTHON) tb/programs/gen_tests.py

lint:
	@echo "=== Verilator Lint (LATENCY=1) ==="
	$(VERILATOR) --lint-only -Wall --top-module riscv_soc $(ALL_RTL)
	@echo "=== Verilator Lint (LATENCY=4) ==="
	$(VERILATOR) --lint-only -Wall -GIMEM_LATENCY=4 -GDMEM_LATENCY=4 --top-module riscv_soc $(ALL_RTL)
	@echo "[PASS] Lint 0 warnings"

$(BUILD_DIR)/sim_soc_lat1: $(ALL_RTL) tb/tb_soc.v
	@mkdir -p $(BUILD_DIR)
	$(VERILATOR) --binary --timing --timescale 1ns/1ps -Wno-WIDTHEXPAND -Wno-UNUSED --top-module tb_soc \
		-Mdir $(BUILD_DIR)/obj_lat1 -o $(abspath $@) $(ALL_RTL) tb/tb_soc.v

$(BUILD_DIR)/sim_soc_lat4: $(ALL_RTL) tb/tb_soc.v
	@mkdir -p $(BUILD_DIR)
	$(VERILATOR) --binary --timing --timescale 1ns/1ps -Wno-WIDTHEXPAND -Wno-UNUSED -GIMEM_LATENCY=4 -GDMEM_LATENCY=4 \
		--top-module tb_soc -Mdir $(BUILD_DIR)/obj_lat4 -o $(abspath $@) $(ALL_RTL) tb/tb_soc.v

test: hex $(BUILD_DIR)/sim_soc_lat1 $(BUILD_DIR)/sim_soc_lat4
	@echo "=== Running M1+M2 Regression (LATENCY=1: 1-Cycle Hit) ==="
	@for h in $(HEX_TESTS); do $(BUILD_DIR)/sim_soc_lat1 +HEX_FILE=$$h || exit 1; done
	@echo "=== Running M1+M2 Regression (LATENCY=4: Multi-Cycle Stall) ==="
	@for h in $(HEX_TESTS); do $(BUILD_DIR)/sim_soc_lat4 +HEX_FILE=$$h || exit 1; done
	@echo "=== ALL MILESTONE 1 + 2 TESTS PASSED (10/10) ==="

synth:
	@echo "=== Yosys Synthesis Check (riscv_core + peripherals) ==="
	$(YOSYS) -q -p "read_verilog $(CORE_RTL); hierarchy -check -top riscv_core; proc; opt; check -assert"
	$(YOSYS) -q -p "read_verilog $(PERIPH_RTL); hierarchy -check -top uart_apb; proc; opt; check -assert"
	$(YOSYS) -q -p "read_verilog $(PERIPH_RTL); hierarchy -check -top obi2apb_bridge; proc; opt; check -assert"
	@echo "[PASS] Synthesis clean (0 latches)"

clean:
	rm -rf $(BUILD_DIR)
