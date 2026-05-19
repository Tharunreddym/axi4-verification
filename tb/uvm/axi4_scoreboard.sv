//-----------------------------------------------------------------------------
// Class: axi4_scoreboard
// Description: Shadow-memory scoreboard.  Every write burst updates the
//              shadow at the correct byte addresses.  Every read burst
//              compares RTL data against the shadow byte-by-byte.
//-----------------------------------------------------------------------------
class axi4_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(axi4_scoreboard)

    // Analysis exports
    uvm_analysis_imp_decl(_write)
    uvm_analysis_imp_decl(_read)

    uvm_analysis_imp_write #(axi4_seq_item, axi4_scoreboard)  write_export;
    uvm_analysis_imp_read  #(axi4_seq_item, axi4_scoreboard)  read_export;

    // Shadow memory – associative (byte-addressable)
    bit [7:0] shadow_mem [bit [31:0]];

    // Counters
    int unsigned write_txn_cnt;
    int unsigned read_txn_cnt;
    int unsigned match_cnt;
    int unsigned mismatch_cnt;

    // ================================================================
    function new(string name = "axi4_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        write_txn_cnt = 0;
        read_txn_cnt  = 0;
        match_cnt     = 0;
        mismatch_cnt  = 0;
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        write_export = new("write_export", this);
        read_export  = new("read_export",  this);
    endfunction

    // ================================================================
    // Write handler – update shadow memory
    // ================================================================
    function void write_write(axi4_seq_item txn);
        bit [31:0] addr;
        int bytes_per_beat;

        write_txn_cnt++;
        addr           = txn.addr;
        bytes_per_beat = 1 << txn.burst_size;

        `uvm_info(get_type_name(), $sformatf("SCB-WR: addr=0x%08h len=%0d", addr, txn.burst_len), UVM_HIGH)

        for (int beat = 0; beat <= txn.burst_len; beat++) begin
            bit [31:0] aligned = {addr[31:2], 2'b00};
            for (int b = 0; b < 4; b++) begin
                if (txn.strb[beat][b])
                    shadow_mem[aligned + b] = txn.data[beat][b*8 +: 8];
            end
            // Address update
            if (txn.burst_type == 2'b01)      // INCR
                addr = addr + bytes_per_beat;
            // FIXED: addr unchanged
        end
    endfunction

    // ================================================================
    // Read handler – compare RTL data against shadow
    // ================================================================
    function void write_read(axi4_seq_item txn);
        bit [31:0] addr;
        int bytes_per_beat;
        bit [7:0] expected_byte;
        bit [7:0] actual_byte;
        bit beat_ok;

        read_txn_cnt++;
        addr           = txn.addr;
        bytes_per_beat = 1 << txn.burst_size;

        `uvm_info(get_type_name(), $sformatf("SCB-RD: addr=0x%08h len=%0d", addr, txn.burst_len), UVM_HIGH)

        for (int beat = 0; beat <= txn.burst_len; beat++) begin
            bit [31:0] aligned = {addr[31:2], 2'b00};
            beat_ok = 1;

            for (int b = 0; b < 4; b++) begin
                expected_byte = shadow_mem.exists(aligned + b) ? shadow_mem[aligned + b] : 8'h00;
                actual_byte   = txn.data[beat][b*8 +: 8];

                if (actual_byte !== expected_byte) begin
                    `uvm_error(get_type_name(),
                        $sformatf("MISMATCH @ addr=0x%08h byte=%0d : exp=0x%02h act=0x%02h",
                                  aligned + b, b, expected_byte, actual_byte))
                    beat_ok = 0;
                end
            end

            if (beat_ok)
                match_cnt++;
            else
                mismatch_cnt++;

            if (txn.burst_type == 2'b01)
                addr = addr + bytes_per_beat;
        end
    endfunction

    // ================================================================
    // Report phase – summary
    // ================================================================
    function void report_phase(uvm_phase phase);
        `uvm_info(get_type_name(), $sformatf({
            "\n========================================\n",
            "      AXI4 SCOREBOARD SUMMARY\n",
            "========================================\n",
            "  Write transactions : %0d\n",
            "  Read  transactions : %0d\n",
            "  Matching beats     : %0d\n",
            "  Mismatched beats   : %0d\n",
            "========================================"},
            write_txn_cnt, read_txn_cnt, match_cnt, mismatch_cnt), UVM_LOW)

        if (mismatch_cnt > 0)
            `uvm_error(get_type_name(), $sformatf("FAIL – %0d mismatched beat(s) detected!", mismatch_cnt))
        else
            `uvm_info(get_type_name(), "PASS – All read data matched shadow memory.", UVM_LOW)
    endfunction

endclass
