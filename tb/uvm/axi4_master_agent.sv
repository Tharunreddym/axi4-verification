//-----------------------------------------------------------------------------
// Class: axi4_master_agent
// Description: Active UVM agent containing a master driver, monitor, and
//              sequencer.  Drives AXI4 transactions toward the DUT slave.
//-----------------------------------------------------------------------------
class axi4_master_agent extends uvm_agent;

    `uvm_component_utils(axi4_master_agent)

    axi4_master_driver  driver;
    axi4_monitor        monitor;
    uvm_sequencer #(axi4_seq_item) sequencer;

    // ================================================================
    function new(string name = "axi4_master_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        monitor = axi4_monitor::type_id::create("monitor", this);

        if (get_is_active() == UVM_ACTIVE) begin
            driver    = axi4_master_driver::type_id::create("driver", this);
            sequencer = uvm_sequencer#(axi4_seq_item)::type_id::create("sequencer", this);
        end
    endfunction

    // ================================================================
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        if (get_is_active() == UVM_ACTIVE)
            driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction

endclass
