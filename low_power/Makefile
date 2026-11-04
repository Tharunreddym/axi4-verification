IVERILOG ?= iverilog
VVP ?= vvp
BUILD_DIR ?= build

.PHONY: test clean

test: $(BUILD_DIR)/axi4_slave_ctrl_lp_tb
	$(VVP) $<

$(BUILD_DIR)/axi4_slave_ctrl_lp_tb: axi4_slave_ctrl_lp.sv tb/axi4_slave_ctrl_lp_tb.sv
	mkdir -p $(BUILD_DIR)
	$(IVERILOG) -g2012 -s axi4_slave_ctrl_lp_tb -o $@ $^

clean:
	rm -rf $(BUILD_DIR)
