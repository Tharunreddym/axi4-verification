//-----------------------------------------------------------------------------
// Class: burst_read_test
// Description: Test focusing on read-path verification.  Pre-fills memory
//              with known data via writes, then exercises single, burst,
//              and FIXED-type reads.
//-----------------------------------------------------------------------------
class burst_read_test extends base_test;

    `uvm_component_utils(burst_read_test)

    function new(string name = "burst_read_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        axi4_burst_write_seq  wr_seq;
        axi4_burst_read_seq   rd_seq;
        axi4_single_read_seq  single_rd;
        axi4_fixed_burst_seq  fixed_seq;

        phase.raise_objection(this, "burst_read_test running");
        `uvm_info(get_type_name(), "=== Burst Read Test: starting ===", UVM_LOW)

        // --- Pre-fill: burst write 16 beats at address 0x0000 ---
        wr_seq = axi4_burst_write_seq::type_id::create("wr_prefill");
        wr_seq.start_addr = 32'h0000_0000;
        wr_seq.len        = 8'd15;
        wr_seq.start(env.master_agent.sequencer);

        // --- Single-beat read from address 0x0000 ---
        single_rd = axi4_single_read_seq::type_id::create("single_rd");
        single_rd.target_addr = 32'h0000_0000;
        single_rd.start(env.master_agent.sequencer);

        // --- 4-beat burst read from address 0x0010 ---
        rd_seq = axi4_burst_read_seq::type_id::create("burst_rd_4");
        rd_seq.start_addr = 32'h0000_0010;
        rd_seq.len        = 8'd3;
        rd_seq.start(env.master_agent.sequencer);

        // --- 8-beat burst read from address 0x0000 ---
        rd_seq = axi4_burst_read_seq::type_id::create("burst_rd_8");
        rd_seq.start_addr = 32'h0000_0000;
        rd_seq.len        = 8'd7;
        rd_seq.start(env.master_agent.sequencer);

        // --- 16-beat full burst read ---
        rd_seq = axi4_burst_read_seq::type_id::create("burst_rd_16");
        rd_seq.start_addr = 32'h0000_0000;
        rd_seq.len        = 8'd15;
        rd_seq.start(env.master_agent.sequencer);

        // --- FIXED burst test ---
        fixed_seq = axi4_fixed_burst_seq::type_id::create("fixed_seq");
        fixed_seq.start(env.master_agent.sequencer);

        #200;
        phase.drop_objection(this, "burst_read_test complete");
    endtask

endclass
