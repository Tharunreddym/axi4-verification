//-----------------------------------------------------------------------------
// Class: axi4_monitor
// Description: Passive UVM monitor that observes AXI4 bus transactions
//              through the virtual interface and broadcasts completed
//              transactions to the scoreboard and coverage via analysis ports.
//-----------------------------------------------------------------------------
class axi4_monitor extends uvm_monitor;

    `uvm_component_utils(axi4_monitor)

    virtual axi4_if vif;

    uvm_analysis_port #(axi4_seq_item) write_ap;
    uvm_analysis_port #(axi4_seq_item) read_ap;

    // ================================================================
    function new(string name = "axi4_monitor", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        write_ap = new("write_ap", this);
        read_ap  = new("read_ap",  this);

        if (!uvm_config_db#(virtual axi4_if)::get(this, "", "axi4_vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface not found for axi4_monitor")
    endfunction

    // ================================================================
    task run_phase(uvm_phase phase);
        @(posedge vif.ARESETn);

        fork
            monitor_writes();
            monitor_reads();
        join
    endtask

    // ================================================================
    // Write channel monitor – captures AW + W beats + B response
    // ================================================================
    task monitor_writes();
        axi4_seq_item txn;

        forever begin
            txn = axi4_seq_item::type_id::create("wr_mon_txn");
            txn.txn_type = AXI4_WRITE;

            // ---- Capture Write Address handshake ----
            @(posedge vif.ACLK);
            while (!(vif.AWVALID && vif.AWREADY)) @(posedge vif.ACLK);

            txn.addr       = vif.AWADDR;
            txn.burst_len  = vif.AWLEN;
            txn.burst_size = vif.AWSIZE;
            txn.burst_type = vif.AWBURST;
            txn.id         = vif.AWID;
            txn.data       = new[vif.AWLEN + 1];
            txn.strb       = new[vif.AWLEN + 1];

            // ---- Capture Write Data beats ----
            for (int beat = 0; beat <= txn.burst_len; beat++) begin
                @(posedge vif.ACLK);
                while (!(vif.WVALID && vif.WREADY)) @(posedge vif.ACLK);
                txn.data[beat] = vif.WDATA;
                txn.strb[beat] = vif.WSTRB;
            end

            // ---- Capture Write Response handshake ----
            @(posedge vif.ACLK);
            while (!(vif.BVALID && vif.BREADY)) @(posedge vif.ACLK);
            txn.resp = vif.BRESP;

            `uvm_info(get_type_name(), $sformatf("MON-WR: addr=0x%08h len=%0d resp=%02b",
                      txn.addr, txn.burst_len, txn.resp), UVM_HIGH)

            write_ap.write(txn);
        end
    endtask

    // ================================================================
    // Read channel monitor – captures AR + R beats
    // ================================================================
    task monitor_reads();
        axi4_seq_item txn;

        forever begin
            txn = axi4_seq_item::type_id::create("rd_mon_txn");
            txn.txn_type = AXI4_READ;

            // ---- Capture Read Address handshake ----
            @(posedge vif.ACLK);
            while (!(vif.ARVALID && vif.ARREADY)) @(posedge vif.ACLK);

            txn.addr       = vif.ARADDR;
            txn.burst_len  = vif.ARLEN;
            txn.burst_size = vif.ARSIZE;
            txn.burst_type = vif.ARBURST;
            txn.id         = vif.ARID;
            txn.data       = new[vif.ARLEN + 1];
            txn.strb       = new[vif.ARLEN + 1];

            // ---- Capture Read Data beats ----
            for (int beat = 0; beat <= txn.burst_len; beat++) begin
                @(posedge vif.ACLK);
                while (!(vif.RVALID && vif.RREADY)) @(posedge vif.ACLK);

                txn.data[beat] = vif.RDATA;
                txn.resp       = vif.RRESP;
            end

            `uvm_info(get_type_name(), $sformatf("MON-RD: addr=0x%08h len=%0d resp=%02b",
                      txn.addr, txn.burst_len, txn.resp), UVM_HIGH)

            read_ap.write(txn);
        end
    endtask

endclass
