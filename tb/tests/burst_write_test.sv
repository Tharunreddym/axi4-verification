//-----------------------------------------------------------------------------
// Class: burst_write_test
// Description: Directed test exercising single and burst write scenarios.
//              Writes incrementing data at multiple addresses, then reads
//              back to confirm scoreboard matching.
//-----------------------------------------------------------------------------
class burst_write_test extends base_test;

    `uvm_component_utils(burst_write_test)

    function new(string name = "burst_write_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        axi4_single_write_seq   single_wr;
        axi4_burst_write_seq    burst_wr;
        axi4_single_read_seq    single_rd;
        axi4_burst_read_seq     burst_rd;

        phase.raise_objection(this, "burst_write_test running");
        `uvm_info(get_type_name(), "=== Burst Write Test: starting ===", UVM_LOW)

        // --- Single write + read-back ---
        single_wr = axi4_single_write_seq::type_id::create("single_wr");
        single_wr.target_addr = 32'h0000_0000;
        single_wr.write_data  = 32'hDEAD_BEEF;
        single_wr.start(env.master_agent.sequencer);

        single_rd = axi4_single_read_seq::type_id::create("single_rd");
        single_rd.target_addr = 32'h0000_0000;
        single_rd.start(env.master_agent.sequencer);

        // --- Burst write (8 beats) + read-back ---
        burst_wr = axi4_burst_write_seq::type_id::create("burst_wr");
        burst_wr.start_addr = 32'h0000_0100;
        burst_wr.len        = 8'd7;
        burst_wr.start(env.master_agent.sequencer);

        burst_rd = axi4_burst_read_seq::type_id::create("burst_rd");
        burst_rd.start_addr = 32'h0000_0100;
        burst_rd.len        = 8'd7;
        burst_rd.start(env.master_agent.sequencer);

        // --- Burst write (16 beats – max constrained) + read-back ---
        burst_wr = axi4_burst_write_seq::type_id::create("burst_wr_max");
        burst_wr.start_addr = 32'h0000_0200;
        burst_wr.len        = 8'd15;
        burst_wr.start(env.master_agent.sequencer);

        burst_rd = axi4_burst_read_seq::type_id::create("burst_rd_max");
        burst_rd.start_addr = 32'h0000_0200;
        burst_rd.len        = 8'd15;
        burst_rd.start(env.master_agent.sequencer);

        #200;
        phase.drop_objection(this, "burst_write_test complete");
    endtask

endclass
