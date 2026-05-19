//-----------------------------------------------------------------------------
// Class: axi4_slave_agent
// Description: Passive UVM agent for slave-side observation.  The RTL
//              slave (DUT) handles responses; this agent is passive by
//              default.  Set to UVM_ACTIVE to use the reactive slave driver.
//-----------------------------------------------------------------------------
class axi4_slave_agent extends uvm_agent;

    `uvm_component_utils(axi4_slave_agent)

    axi4_slave_driver  driver;
    axi4_monitor       monitor;

    // ================================================================
    function new(string name = "axi4_slave_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        monitor = axi4_monitor::type_id::create("monitor", this);

        if (get_is_active() == UVM_ACTIVE) begin
            driver = axi4_slave_driver::type_id::create("driver", this);
        end
    endfunction

    // ================================================================
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        // Slave driver is standalone (reactive), no sequencer needed
    endfunction

endclass
