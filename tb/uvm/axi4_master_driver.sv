//-----------------------------------------------------------------------------
// Class: axi4_master_driver
// Description: UVM driver that converts axi4_seq_item transactions into
//              pin-level AXI4 stimulus on all 5 channels.
//              Handles VALID/READY handshaking per the AXI4 specification.
//-----------------------------------------------------------------------------
class axi4_master_driver extends uvm_driver #(axi4_seq_item);

    `uvm_component_utils(axi4_master_driver)

    virtual axi4_if vif;

    // ================================================================
    // Constructor
    // ================================================================
    function new(string name = "axi4_master_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    // Build phase – retrieve virtual interface
    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual axi4_if)::get(this, "", "axi4_vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface not found for axi4_master_driver")
    endfunction

    // ================================================================
    // Run phase – fetch items and drive
    // ================================================================
    task run_phase(uvm_phase phase);
        axi4_seq_item req;

        // Initialise all master outputs to idle
        reset_master_signals();

        // Wait for reset de-assertion
        @(posedge vif.ARESETn);
        @(posedge vif.ACLK);

        forever begin
            seq_item_port.get_next_item(req);
            `uvm_info(get_type_name(), $sformatf("Driving transaction: %s", req.convert2string()), UVM_HIGH)

            case (req.txn_type)
                AXI4_WRITE: drive_write(req);
                AXI4_READ:  drive_read(req);
            endcase

            seq_item_port.item_done();
        end
    endtask

    // ================================================================
    // Reset all master-driven signals to safe defaults
    // ================================================================
    task reset_master_signals();
        vif.AWVALID <= 1'b0;
        vif.AWADDR  <= '0;
        vif.AWLEN   <= '0;
        vif.AWSIZE  <= '0;
        vif.AWBURST <= '0;
        vif.AWID    <= '0;
        vif.WVALID  <= 1'b0;
        vif.WDATA   <= '0;
        vif.WSTRB   <= '0;
        vif.WLAST   <= 1'b0;
        vif.BREADY  <= 1'b0;
        vif.ARVALID <= 1'b0;
        vif.ARADDR  <= '0;
        vif.ARLEN   <= '0;
        vif.ARSIZE  <= '0;
        vif.ARBURST <= '0;
        vif.ARID    <= '0;
        vif.RREADY  <= 1'b0;
    endtask

    // ================================================================
    // Drive a WRITE transaction (AW → W beats → B handshake)
    // ================================================================
    task drive_write(axi4_seq_item txn);
        // ----- Write Address Phase -----
        // Drive on the falling edge so the DUT and monitors sample stable
        // values on the next rising edge. This avoids racey write-beat
        // sampling with always_ff logic.
        @(negedge vif.ACLK);
        vif.AWVALID <= 1'b1;
        vif.AWADDR  <= txn.addr;
        vif.AWLEN   <= txn.burst_len;
        vif.AWSIZE  <= txn.burst_size;
        vif.AWBURST <= txn.burst_type;
        vif.AWID    <= txn.id;

        // Wait for AWREADY handshake
        do @(posedge vif.ACLK);
        while (!vif.AWREADY);

        @(negedge vif.ACLK);
        vif.AWVALID <= 1'b0;

        // ----- Write Data Phase (beat by beat) -----
        for (int beat = 0; beat <= txn.burst_len; beat++) begin
            @(negedge vif.ACLK);
            vif.WVALID <= 1'b1;
            vif.WDATA  <= txn.data[beat];
            vif.WSTRB  <= txn.strb[beat];
            vif.WLAST  <= (beat == txn.burst_len) ? 1'b1 : 1'b0;

            // Wait for WREADY handshake
            do @(posedge vif.ACLK);
            while (!vif.WREADY);
        end

        @(negedge vif.ACLK);
        vif.WVALID <= 1'b0;
        vif.WLAST  <= 1'b0;
        vif.WDATA   <= '0;
        vif.WSTRB   <= '0;

        // ----- Write Response Phase -----
        @(negedge vif.ACLK);
        vif.BREADY <= 1'b1;
        do @(posedge vif.ACLK);
        while (!vif.BVALID);
        txn.resp = vif.BRESP;

        @(negedge vif.ACLK);
        vif.BREADY <= 1'b0;

        `uvm_info(get_type_name(), $sformatf("Write complete – addr=0x%08h resp=%02b", txn.addr, txn.resp), UVM_MEDIUM)
    endtask

    // ================================================================
    // Drive a READ transaction (AR → R beats handshake)
    // ================================================================
    task drive_read(axi4_seq_item txn);
        // ----- Read Address Phase -----
        @(posedge vif.ACLK);
        vif.ARVALID <= 1'b1;
        vif.ARADDR  <= txn.addr;
        vif.ARLEN   <= txn.burst_len;
        vif.ARSIZE  <= txn.burst_size;
        vif.ARBURST <= txn.burst_type;
        vif.ARID    <= txn.id;

        // Wait for ARREADY handshake
        do @(posedge vif.ACLK);
        while (!vif.ARREADY);
        vif.ARVALID <= 1'b0;

        // ----- Read Data Phase (beat by beat) -----
        vif.RREADY <= 1'b1;
        for (int beat = 0; beat <= txn.burst_len; beat++) begin
            do @(posedge vif.ACLK);
            while (!vif.RVALID);

            txn.data[beat] = vif.RDATA;
            txn.resp       = vif.RRESP;

            if (beat == txn.burst_len) begin
                if (!vif.RLAST)
                    `uvm_error(get_type_name(), "RLAST not asserted on final read beat!")
            end
        end
        @(posedge vif.ACLK);
        vif.RREADY <= 1'b0;

        `uvm_info(get_type_name(), $sformatf("Read complete – addr=0x%08h beats=%0d", txn.addr, txn.burst_len+1), UVM_MEDIUM)
    endtask

endclass
