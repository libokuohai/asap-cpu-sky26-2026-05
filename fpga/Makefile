# Tang Nano 9K build flow for the TinyTapeout project.
# Reuses the RTL in ../src so the same Verilog drives both ASIC and FPGA.

OSS_BIN  ?= /home/lbkh/opt/oss-cad-suite/bin
YOSYS    ?= $(OSS_BIN)/yosys
NEXTPNR  ?= $(OSS_BIN)/nextpnr-himbaechel
PACK     ?= $(OSS_BIN)/gowin_pack
LOADER   ?= $(OSS_BIN)/openFPGALoader

DEVICE   ?= GW1NR-LV9QN88PC6/I5
FAMILY   ?= GW1N-9C
BOARD    ?= tangnano9k

TOP      ?= top
BUILD    ?= build
CST      := tang_nano_9k.cst

# Source files. Mirror info.yaml's source_files list -- if you add modules
# in ../src and instantiate them from project.v, list them here too.
TT_SRCS  := ../src/project.v ../src/controller.v ../src/pc.v ../src/mar.v ../src/ir.v \
            ../src/out_reg.v ../src/register.v ../src/alu.v ../src/ram.v ../src/display.v
FPGA_SRCS := top.v
ALL_SRCS := $(FPGA_SRCS) $(TT_SRCS)

.PHONY: all bitstream flash flash-perm clean info

all: bitstream

bitstream: $(BUILD)/$(TOP).fs

$(BUILD):
	mkdir -p $@

$(BUILD)/$(TOP).json: $(ALL_SRCS) | $(BUILD)
	$(YOSYS) -p "read_verilog -noautowire $(ALL_SRCS); synth_gowin -top $(TOP) -json $@" \
	    -l $(BUILD)/yosys.log

$(BUILD)/$(TOP)_pnr.json: $(BUILD)/$(TOP).json $(CST)
	$(NEXTPNR) --device "$(DEVICE)" \
	    --vopt family=$(FAMILY) \
	    --vopt cst=$(CST) \
	    --json $< \
	    --write $@ \
	    -l $(BUILD)/nextpnr.log

$(BUILD)/$(TOP).fs: $(BUILD)/$(TOP)_pnr.json
	$(PACK) -d $(FAMILY) -o $@ $<

# Flash to volatile SRAM (lost on power-cycle, fast iteration)
flash: $(BUILD)/$(TOP).fs
	$(LOADER) -b $(BOARD) $<

# Program the on-board SPI flash (persists across power-cycle)
flash-perm: $(BUILD)/$(TOP).fs
	$(LOADER) -b $(BOARD) -f $<

info:
	@echo "Device:  $(DEVICE)"
	@echo "Family:  $(FAMILY)"
	@echo "Board:   $(BOARD)"
	@echo "Top:     $(TOP)"
	@echo "Sources: $(ALL_SRCS)"
	@echo "CST:     $(CST)"

clean:
	rm -rf $(BUILD)
