//-----------------------------------------------------------------------------
// Package: axi4_pkg
// Description: Compilation-order package for all AXI4 UVM components.
//-----------------------------------------------------------------------------
package axi4_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // Typedefs shared across the package
    typedef enum bit {
        AXI4_WRITE = 1'b0,
        AXI4_READ  = 1'b1
    } axi4_txn_type_e;

    typedef enum bit [1:0] {
        AXI4_BURST_FIXED = 2'b00,
        AXI4_BURST_INCR  = 2'b01,
        AXI4_BURST_WRAP  = 2'b10
    } axi4_burst_type_e;

    typedef enum bit [1:0] {
        AXI4_RESP_OKAY   = 2'b00,
        AXI4_RESP_EXOKAY = 2'b01,
        AXI4_RESP_SLVERR = 2'b10,
        AXI4_RESP_DECERR = 2'b11
    } axi4_resp_e;

    // Include UVM components in dependency order
    `include "axi4_seq_item.sv"
    `include "axi4_master_driver.sv"
    `include "axi4_slave_driver.sv"
    `include "axi4_monitor.sv"
    `include "axi4_scoreboard.sv"
    `include "axi4_coverage.sv"
    `include "axi4_master_agent.sv"
    `include "axi4_slave_agent.sv"
    `include "axi4_env.sv"
    `include "axi4_sequences.sv"

endpackage
