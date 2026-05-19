//-----------------------------------------------------------------------------
// Class: axi4_env
// Description: UVM environment that instantiates master agent, slave agent,
//              scoreboard, and coverage collector, then wires analysis ports.
//-----------------------------------------------------------------------------
class axi4_env extends uvm_env;

    `uvm_component_utils(axi4_env)

    axi4_master_agent  master_agent;
    axi4_slave_agent   slave_agent;
    axi4_scoreboard    scoreboard;
    axi4_coverage      coverage_coll;

    // ================================================================
    function new(string name = "axi4_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        master_agent  = axi4_master_agent::type_id::create("master_agent", this);
        slave_agent   = axi4_slave_agent::type_id::create("slave_agent",  this);
        scoreboard    = axi4_scoreboard::type_id::create("scoreboard",    this);
        coverage_coll = axi4_coverage::type_id::create("coverage_coll",   this);

        // Master agent is active (drives stimulus)
        uvm_config_db#(uvm_active_passive_enum)::set(this, "master_agent", "is_active", UVM_ACTIVE);
        // Slave agent is passive (RTL slave handles responses)
        uvm_config_db#(uvm_active_passive_enum)::set(this, "slave_agent",  "is_active", UVM_PASSIVE);
    endfunction

    // ================================================================
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        // Monitor write transactions → scoreboard + coverage
        master_agent.monitor.write_ap.connect(scoreboard.write_export);
        master_agent.monitor.write_ap.connect(coverage_coll.analysis_export);

        // Monitor read transactions → scoreboard + coverage
        master_agent.monitor.read_ap.connect(scoreboard.read_export);
        master_agent.monitor.read_ap.connect(coverage_coll.analysis_export);
    endfunction

endclass
