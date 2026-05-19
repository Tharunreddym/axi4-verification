//-----------------------------------------------------------------------------
// Class: axi4_seq_item
// Description: AXI4 transaction object carrying address, burst, data, and
//              response fields with protocol-legal constraints.
//-----------------------------------------------------------------------------
class axi4_seq_item extends uvm_sequence_item;

    // ---- Transaction type ----
    rand axi4_txn_type_e txn_type;

    // ---- Address channel fields ----
    rand bit [31:0] addr;
    rand bit [7:0]  burst_len;    // AWLEN / ARLEN  (beats = len + 1)
    rand bit [2:0]  burst_size;   // AWSIZE / ARSIZE (bytes = 2^size)
    rand bit [1:0]  burst_type;   // 00=FIXED, 01=INCR
    rand bit [3:0]  id;

    // ---- Data (one entry per beat) ----
    rand bit [31:0] data [];
    rand bit [3:0]  strb [];

    // ---- Response (captured after transaction) ----
    bit [1:0] resp;

    // ================================================================
    // Constraints
    // ================================================================

    // Burst length limited to 0-15 for general tests (AXI4 max = 255)
    constraint c_burst_len {
        burst_len inside {[0:15]};
    }

    // Only FIXED and INCR supported by the DUT
    constraint c_burst_type {
        burst_type inside {2'b00, 2'b01};
    }

    // Burst size must not exceed bus width (32-bit → max size = 2)
    constraint c_burst_size {
        burst_size inside {[0:2]};
    }

    // Data array must match the number of beats
    constraint c_data_size {
        data.size() == burst_len + 1;
    }

    // Strobe array matches beats; default all-byte-lanes active
    constraint c_strb_size {
        strb.size() == burst_len + 1;
    }
    constraint c_strb_default {
        foreach (strb[i]) strb[i] == 4'hF;
    }

    // Address word-aligned for 32-bit transfers
    constraint c_addr_align {
        (burst_size == 3'd2) -> (addr[1:0] == 2'b00);
        (burst_size == 3'd1) -> (addr[0]   == 1'b0);
    }

    // Keep address within memory range (4 KB)
    constraint c_addr_range {
        addr < 32'h0000_1000;
    }

    // ================================================================
    // UVM automation macros
    // ================================================================
    `uvm_object_utils_begin(axi4_seq_item)
        `uvm_field_enum(axi4_txn_type_e, txn_type, UVM_ALL_ON)
        `uvm_field_int(addr,       UVM_ALL_ON | UVM_HEX)
        `uvm_field_int(burst_len,  UVM_ALL_ON)
        `uvm_field_int(burst_size, UVM_ALL_ON)
        `uvm_field_int(burst_type, UVM_ALL_ON)
        `uvm_field_int(id,         UVM_ALL_ON)
        `uvm_field_array_int(data, UVM_ALL_ON | UVM_HEX)
        `uvm_field_array_int(strb, UVM_ALL_ON)
        `uvm_field_int(resp,       UVM_ALL_ON)
    `uvm_object_utils_end

    // ================================================================
    // Constructor
    // ================================================================
    function new(string name = "axi4_seq_item");
        super.new(name);
    endfunction

    // ================================================================
    // Pretty-print
    // ================================================================
    function string convert2string();
        string s;
        s = $sformatf("\n---- AXI4 Transaction ----");
        s = {s, $sformatf("\n  Type       : %s", txn_type.name())};
        s = {s, $sformatf("\n  Addr       : 0x%08h", addr)};
        s = {s, $sformatf("\n  Burst Len  : %0d (beats=%0d)", burst_len, burst_len+1)};
        s = {s, $sformatf("\n  Burst Size : %0d (bytes=%0d)", burst_size, 1<<burst_size)};
        s = {s, $sformatf("\n  Burst Type : %s", (burst_type==2'b00) ? "FIXED" : "INCR")};
        s = {s, $sformatf("\n  ID         : %0d", id)};
        for (int i = 0; i < data.size(); i++)
            s = {s, $sformatf("\n  Data[%0d]    : 0x%08h  strb=0x%01h", i, data[i], strb[i])};
        s = {s, $sformatf("\n  Resp       : %02b", resp)};
        s = {s, "\n--------------------------\n"};
        return s;
    endfunction

endclass
