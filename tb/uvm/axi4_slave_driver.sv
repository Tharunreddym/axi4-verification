//-----------------------------------------------------------------------------
// Class: axi4_slave_driver
// Description: Reactive UVM slave driver.  Can be used in place of the RTL
//              slave for master-DUT verification scenarios.  Implements a
//              simple byte-addressable memory and responds to AXI4 requests.
//-----------------------------------------------------------------------------
class axi4_slave_driver extends uvm_driver #(axi4_seq_item);

    `uvm_component_utils(axi4_slave_driver)

    virtual axi4_if vif;

    // Internal shadow memory (associative array – unlimited address space)
    bit [7:0] slave_mem [bit [31:0]];

    // ================================================================
    function new(string name = "axi4_slave_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual axi4_if)::get(this, "", "axi4_vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface not found for axi4_slave_driver")
    endfunction

    // ================================================================
    task run_phase(uvm_phase phase);
        reset_slave_signals();
        @(posedge vif.ARESETn);

        fork
            serve_writes();
            serve_reads();
        join
    endtask

    // ================================================================
    task reset_slave_signals();
        vif.AWREADY <= 1'b0;
        vif.WREADY  <= 1'b0;
        vif.BVALID  <= 1'b0;
        vif.BRESP   <= 2'b00;
        vif.BID     <= '0;
        vif.ARREADY <= 1'b0;
        vif.RVALID  <= 1'b0;
        vif.RDATA   <= '0;
        vif.RRESP   <= 2'b00;
        vif.RLAST   <= 1'b0;
        vif.RID     <= '0;
    endtask

    // ================================================================
    // Write responder
    // ================================================================
    task serve_writes();
        logic [31:0] addr;
        logic [7:0]  len;
        logic [2:0]  size;
        logic [1:0]  burst;
        logic [3:0]  tid;

        forever begin
            // -- AW handshake --
            vif.AWREADY <= 1'b1;
            do @(posedge vif.ACLK);
            while (!vif.AWVALID);
            addr  = vif.AWADDR;
            len   = vif.AWLEN;
            size  = vif.AWSIZE;
            burst = vif.AWBURST;
            tid   = vif.AWID;
            @(posedge vif.ACLK);
            vif.AWREADY <= 1'b0;

            // -- W beats --
            for (int beat = 0; beat <= len; beat++) begin
                vif.WREADY <= 1'b1;
                do @(posedge vif.ACLK);
                while (!vif.WVALID);

                for (int b = 0; b < 4; b++) begin
                    if (vif.WSTRB[b])
                        slave_mem[{addr[31:2], 2'b00} + b] = vif.WDATA[b*8 +: 8];
                end

                if (burst == 2'b01)
                    addr = addr + (1 << size);  // INCR
                // FIXED: addr unchanged
            end
            vif.WREADY <= 1'b0;

            // -- B response --
            @(posedge vif.ACLK);
            vif.BVALID <= 1'b1;
            vif.BRESP  <= 2'b00;
            vif.BID    <= tid;
            do @(posedge vif.ACLK);
            while (!vif.BREADY);
            vif.BVALID <= 1'b0;
        end
    endtask

    // ================================================================
    // Read responder
    // ================================================================
    task serve_reads();
        logic [31:0] addr;
        logic [7:0]  len;
        logic [2:0]  size;
        logic [1:0]  burst;
        logic [3:0]  tid;

        forever begin
            // -- AR handshake --
            vif.ARREADY <= 1'b1;
            do @(posedge vif.ACLK);
            while (!vif.ARVALID);
            addr  = vif.ARADDR;
            len   = vif.ARLEN;
            size  = vif.ARSIZE;
            burst = vif.ARBURST;
            tid   = vif.ARID;
            @(posedge vif.ACLK);
            vif.ARREADY <= 1'b0;

            // -- R beats --
            for (int beat = 0; beat <= len; beat++) begin
                logic [31:0] rdata;
                for (int b = 0; b < 4; b++) begin
                    if (slave_mem.exists({addr[31:2], 2'b00} + b))
                        rdata[b*8 +: 8] = slave_mem[{addr[31:2], 2'b00} + b];
                    else
                        rdata[b*8 +: 8] = 8'h00;
                end

                @(posedge vif.ACLK);
                vif.RVALID <= 1'b1;
                vif.RDATA  <= rdata;
                vif.RRESP  <= 2'b00;
                vif.RID    <= tid;
                vif.RLAST  <= (beat == len) ? 1'b1 : 1'b0;

                do @(posedge vif.ACLK);
                while (!vif.RREADY);

                if (burst == 2'b01)
                    addr = addr + (1 << size);
            end
            vif.RVALID <= 1'b0;
            vif.RLAST  <= 1'b0;
        end
    endtask

endclass
