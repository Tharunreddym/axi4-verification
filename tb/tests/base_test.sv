//-----------------------------------------------------------------------------
// Class: base_test
// Description: Base UVM test – builds the environment, configures the
//              virtual interface, and provides a common run_phase skeleton.
//              All specific tests extend from this class.
//-----------------------------------------------------------------------------
class base_test extends uvm_test;

    `uvm_component_utils(base_test)

    axi4_env env;

    // ================================================================
    function new(string name = "base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = axi4_env::type_id::create("env", this);
    endfunction

    // ================================================================
    function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        uvm_top.print_topology();
    endfunction

    // ================================================================
    task run_phase(uvm_phase phase);
        phase.raise_objection(this, "base_test running");

        `uvm_info(get_type_name(), "=== Base test: starting ===", UVM_LOW)

        // Default: run a simple write-then-read sequence
        begin
            axi4_write_read_seq seq;
            seq = axi4_write_read_seq::type_id::create("seq");
            seq.start(env.master_agent.sequencer);
        end

        #100;
        phase.drop_objection(this, "base_test complete");
    endtask

    // ================================================================
    function void report_phase(uvm_phase phase);
        uvm_report_server svr = uvm_report_server::get_server();
        if (svr.get_severity_count(UVM_ERROR) > 0 || svr.get_severity_count(UVM_FATAL) > 0)
            `uvm_info(get_type_name(), "\n*** TEST FAILED ***", UVM_NONE)
        else
            `uvm_info(get_type_name(), "\n*** TEST PASSED ***", UVM_NONE)
    endfunction

endclass
