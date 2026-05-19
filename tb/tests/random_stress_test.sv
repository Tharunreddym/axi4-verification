//-----------------------------------------------------------------------------
// Class: random_stress_test
// Description: Constrained-random stress test.  Fires hundreds of
//              randomised write-then-read-back sequences, back-to-back
//              bursts, and max-length stress to maximise coverage.
//-----------------------------------------------------------------------------
class random_stress_test extends base_test;

    `uvm_component_utils(random_stress_test)

    function new(string name = "random_stress_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        axi4_write_read_seq   wr_rd_seq;
        axi4_back_to_back_seq b2b_seq;
        axi4_max_burst_seq    max_seq;
        axi4_fixed_burst_seq  fixed_seq;

        phase.raise_objection(this, "random_stress_test running");
        `uvm_info(get_type_name(), "=== Random Stress Test: starting ===", UVM_LOW)

        // --- Phase 1: 50 randomised write-then-read-back pairs ---
        repeat (50) begin
            wr_rd_seq = axi4_write_read_seq::type_id::create("wr_rd_seq");
            assert(wr_rd_seq.randomize());
            wr_rd_seq.start(env.master_agent.sequencer);
        end

        // --- Phase 2: Back-to-back burst storms (10 rounds) ---
        repeat (10) begin
            b2b_seq = axi4_back_to_back_seq::type_id::create("b2b_seq");
            assert(b2b_seq.randomize());
            b2b_seq.start(env.master_agent.sequencer);
        end

        // --- Phase 3: Max-length burst stress (5 rounds) ---
        repeat (5) begin
            max_seq = axi4_max_burst_seq::type_id::create("max_seq");
            max_seq.start(env.master_agent.sequencer);
        end

        // --- Phase 4: FIXED burst coverage ---
        repeat (5) begin
            fixed_seq = axi4_fixed_burst_seq::type_id::create("fixed_seq");
            fixed_seq.start(env.master_agent.sequencer);
        end

        #500;
        phase.drop_objection(this, "random_stress_test complete");
    endtask

endclass
