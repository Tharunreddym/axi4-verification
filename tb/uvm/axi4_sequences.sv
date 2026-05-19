//-----------------------------------------------------------------------------
// File: axi4_sequences.sv
// Description: Library of AXI4 sequences covering fundamental and stress
//              scenarios for verification of the slave memory controller.
//-----------------------------------------------------------------------------

// ============================================================================
// 1. Single Write Sequence
// ============================================================================
class axi4_single_write_seq extends uvm_sequence #(axi4_seq_item);
    `uvm_object_utils(axi4_single_write_seq)

    rand bit [31:0] target_addr;
    rand bit [31:0] write_data;

    constraint c_addr { target_addr < 32'h1000; target_addr[1:0] == 2'b00; }

    function new(string name = "axi4_single_write_seq");
        super.new(name);
    endfunction

    task body();
        axi4_seq_item txn;
        txn = axi4_seq_item::type_id::create("txn");

        start_item(txn);
        assert(txn.randomize() with {
            txn_type   == AXI4_WRITE;
            addr       == target_addr;
            burst_len  == 0;
            burst_size == 3'd2;
            burst_type == 2'b01;
            data.size() == 1;
            data[0]    == write_data;
        });
        finish_item(txn);
    endtask
endclass

// ============================================================================
// 2. Single Read Sequence
// ============================================================================
class axi4_single_read_seq extends uvm_sequence #(axi4_seq_item);
    `uvm_object_utils(axi4_single_read_seq)

    rand bit [31:0] target_addr;

    constraint c_addr { target_addr < 32'h1000; target_addr[1:0] == 2'b00; }

    function new(string name = "axi4_single_read_seq");
        super.new(name);
    endfunction

    task body();
        axi4_seq_item txn;
        txn = axi4_seq_item::type_id::create("txn");

        start_item(txn);
        assert(txn.randomize() with {
            txn_type   == AXI4_READ;
            addr       == target_addr;
            burst_len  == 0;
            burst_size == 3'd2;
            burst_type == 2'b01;
        });
        finish_item(txn);
    endtask
endclass

// ============================================================================
// 3. Burst Write Sequence
// ============================================================================
class axi4_burst_write_seq extends uvm_sequence #(axi4_seq_item);
    `uvm_object_utils(axi4_burst_write_seq)

    rand bit [31:0] start_addr;
    rand bit [7:0]  len;

    constraint c_addr { start_addr < 32'h0F00; start_addr[1:0] == 2'b00; }
    constraint c_len  { len inside {[1:15]}; }

    function new(string name = "axi4_burst_write_seq");
        super.new(name);
    endfunction

    task body();
        axi4_seq_item txn;
        txn = axi4_seq_item::type_id::create("txn");

        start_item(txn);
        assert(txn.randomize() with {
            txn_type   == AXI4_WRITE;
            addr       == start_addr;
            burst_len  == len;
            burst_size == 3'd2;
            burst_type == 2'b01;
        });
        finish_item(txn);
    endtask
endclass

// ============================================================================
// 4. Burst Read Sequence
// ============================================================================
class axi4_burst_read_seq extends uvm_sequence #(axi4_seq_item);
    `uvm_object_utils(axi4_burst_read_seq)

    rand bit [31:0] start_addr;
    rand bit [7:0]  len;

    constraint c_addr { start_addr < 32'h0F00; start_addr[1:0] == 2'b00; }
    constraint c_len  { len inside {[1:15]}; }

    function new(string name = "axi4_burst_read_seq");
        super.new(name);
    endfunction

    task body();
        axi4_seq_item txn;
        txn = axi4_seq_item::type_id::create("txn");

        start_item(txn);
        assert(txn.randomize() with {
            txn_type   == AXI4_READ;
            addr       == start_addr;
            burst_len  == len;
            burst_size == 3'd2;
            burst_type == 2'b01;
        });
        finish_item(txn);
    endtask
endclass

// ============================================================================
// 5. Write-then-Read (same address) Sequence
// ============================================================================
class axi4_write_read_seq extends uvm_sequence #(axi4_seq_item);
    `uvm_object_utils(axi4_write_read_seq)

    rand bit [31:0] target_addr;
    rand bit [7:0]  len;

    constraint c_addr { target_addr < 32'h0F00; target_addr[1:0] == 2'b00; }
    constraint c_len  { len inside {[0:7]}; }

    function new(string name = "axi4_write_read_seq");
        super.new(name);
    endfunction

    task body();
        axi4_seq_item wr_txn, rd_txn;

        // Write
        wr_txn = axi4_seq_item::type_id::create("wr_txn");
        start_item(wr_txn);
        assert(wr_txn.randomize() with {
            txn_type   == AXI4_WRITE;
            addr       == target_addr;
            burst_len  == len;
            burst_size == 3'd2;
            burst_type == 2'b01;
        });
        finish_item(wr_txn);

        // Read back same address & length
        rd_txn = axi4_seq_item::type_id::create("rd_txn");
        start_item(rd_txn);
        assert(rd_txn.randomize() with {
            txn_type   == AXI4_READ;
            addr       == target_addr;
            burst_len  == len;
            burst_size == 3'd2;
            burst_type == 2'b01;
        });
        finish_item(rd_txn);
    endtask
endclass

// ============================================================================
// 6. Back-to-Back Burst Sequence
// ============================================================================
class axi4_back_to_back_seq extends uvm_sequence #(axi4_seq_item);
    `uvm_object_utils(axi4_back_to_back_seq)

    rand int unsigned num_bursts;
    constraint c_cnt { num_bursts inside {[4:8]}; }

    function new(string name = "axi4_back_to_back_seq");
        super.new(name);
    endfunction

    task body();
        axi4_seq_item txn;

        for (int i = 0; i < num_bursts; i++) begin
            txn = axi4_seq_item::type_id::create($sformatf("txn_%0d", i));
            start_item(txn);
            assert(txn.randomize() with {
                burst_size == 3'd2;
                burst_type == 2'b01;
            });
            finish_item(txn);
        end
    endtask
endclass

// ============================================================================
// 7. Max-Length Burst Stress Sequence
// ============================================================================
class axi4_max_burst_seq extends uvm_sequence #(axi4_seq_item);
    `uvm_object_utils(axi4_max_burst_seq)

    function new(string name = "axi4_max_burst_seq");
        super.new(name);
    endfunction

    task body();
        axi4_seq_item wr_txn, rd_txn;

        // Max-length write burst (AWLEN = 15 → 16 beats)
        wr_txn = axi4_seq_item::type_id::create("wr_max");
        start_item(wr_txn);
        assert(wr_txn.randomize() with {
            txn_type   == AXI4_WRITE;
            addr       == 32'h0000_0000;
            burst_len  == 8'd15;
            burst_size == 3'd2;
            burst_type == 2'b01;
        });
        finish_item(wr_txn);

        // Max-length read burst to verify
        rd_txn = axi4_seq_item::type_id::create("rd_max");
        start_item(rd_txn);
        assert(rd_txn.randomize() with {
            txn_type   == AXI4_READ;
            addr       == 32'h0000_0000;
            burst_len  == 8'd15;
            burst_size == 3'd2;
            burst_type == 2'b01;
        });
        finish_item(rd_txn);
    endtask
endclass

// ============================================================================
// 8. Fixed-Burst Sequence (writes/reads to the same address)
// ============================================================================
class axi4_fixed_burst_seq extends uvm_sequence #(axi4_seq_item);
    `uvm_object_utils(axi4_fixed_burst_seq)

    function new(string name = "axi4_fixed_burst_seq");
        super.new(name);
    endfunction

    task body();
        axi4_seq_item wr_txn, rd_txn;

        wr_txn = axi4_seq_item::type_id::create("wr_fixed");
        start_item(wr_txn);
        assert(wr_txn.randomize() with {
            txn_type   == AXI4_WRITE;
            addr       == 32'h0000_0100;
            burst_len  == 8'd3;
            burst_size == 3'd2;
            burst_type == 2'b00;   // FIXED
        });
        finish_item(wr_txn);

        rd_txn = axi4_seq_item::type_id::create("rd_fixed");
        start_item(rd_txn);
        assert(rd_txn.randomize() with {
            txn_type   == AXI4_READ;
            addr       == 32'h0000_0100;
            burst_len  == 8'd0;
            burst_size == 3'd2;
            burst_type == 2'b00;   // FIXED – single beat read-back
        });
        finish_item(rd_txn);
    endtask
endclass
