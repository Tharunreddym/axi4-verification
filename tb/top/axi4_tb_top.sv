//-----------------------------------------------------------------------------
// Module: axi4_tb_top
// Description: Top-level testbench – instantiates DUT, interface, clock /
//              reset generation, and launches UVM via run_test().
//-----------------------------------------------------------------------------
module axi4_tb_top;

    import uvm_pkg::*;
    import axi4_pkg::*;
    `include "uvm_macros.svh"

    // ----------------------------------------------------------------
    // Parameters
    // ----------------------------------------------------------------
    parameter ADDR_WIDTH = 32;
    parameter DATA_WIDTH = 32;
    parameter ID_WIDTH   = 4;
    parameter MEM_DEPTH  = 4096;

    // ----------------------------------------------------------------
    // Clock & Reset
    // ----------------------------------------------------------------
    logic ACLK;
    logic ARESETn;

    initial begin
        ACLK = 1'b0;
        forever #5 ACLK = ~ACLK;   // 100 MHz
    end

    initial begin
        ARESETn = 1'b0;
        repeat (10) @(posedge ACLK);
        ARESETn = 1'b1;
    end

    // ----------------------------------------------------------------
    // Interface instantiation
    // ----------------------------------------------------------------
    axi4_if #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH),
        .ID_WIDTH   (ID_WIDTH)
    ) vif (
        .ACLK    (ACLK),
        .ARESETn (ARESETn)
    );

    // ----------------------------------------------------------------
    // DUT instantiation
    // ----------------------------------------------------------------
    axi4_slave_ctrl #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH),
        .ID_WIDTH   (ID_WIDTH),
        .MEM_DEPTH  (MEM_DEPTH)
    ) dut (
        .ACLK    (ACLK),
        .ARESETn (ARESETn),
        // Write Address Channel
        .AWID    (vif.AWID),
        .AWADDR  (vif.AWADDR),
        .AWLEN   (vif.AWLEN),
        .AWSIZE  (vif.AWSIZE),
        .AWBURST (vif.AWBURST),
        .AWVALID (vif.AWVALID),
        .AWREADY (vif.AWREADY),
        // Write Data Channel
        .WDATA   (vif.WDATA),
        .WSTRB   (vif.WSTRB),
        .WLAST   (vif.WLAST),
        .WVALID  (vif.WVALID),
        .WREADY  (vif.WREADY),
        // Write Response Channel
        .BID     (vif.BID),
        .BRESP   (vif.BRESP),
        .BVALID  (vif.BVALID),
        .BREADY  (vif.BREADY),
        // Read Address Channel
        .ARID    (vif.ARID),
        .ARADDR  (vif.ARADDR),
        .ARLEN   (vif.ARLEN),
        .ARSIZE  (vif.ARSIZE),
        .ARBURST (vif.ARBURST),
        .ARVALID (vif.ARVALID),
        .ARREADY (vif.ARREADY),
        // Read Data Channel
        .RID     (vif.RID),
        .RDATA   (vif.RDATA),
        .RRESP   (vif.RRESP),
        .RLAST   (vif.RLAST),
        .RVALID  (vif.RVALID),
        .RREADY  (vif.RREADY)
    );

    // ----------------------------------------------------------------
    // Bind SVA assertions module to the interface type
    // ----------------------------------------------------------------
    bind axi4_if axi4_assertions #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH),
        .ID_WIDTH   (ID_WIDTH)
    ) u_assertions (.*);

    // ----------------------------------------------------------------
    // UVM configuration & launch
    // ----------------------------------------------------------------
    initial begin
        uvm_config_db#(virtual axi4_if)::set(null, "uvm_test_top.*", "axi4_vif", vif);
        run_test();
    end

    // Simulation timeout guard
    initial begin
        #1_000_000;
        `uvm_fatal("TIMEOUT", "Simulation timed out at 1 ms")
    end

endmodule
