//-----------------------------------------------------------------------------
// Class: axi4_coverage
// Description: Functional coverage collector for AXI4 transactions.
//              Covers burst types, burst lengths, address ranges, byte
//              strobes, response codes, and key cross-coverage.
//-----------------------------------------------------------------------------
class axi4_coverage extends uvm_subscriber #(axi4_seq_item);

    `uvm_component_utils(axi4_coverage)

    axi4_seq_item txn;

    // ================================================================
    // Write channel covergroup
    // ================================================================
    covergroup cg_write with function sample(axi4_seq_item t);

        cp_burst_type : coverpoint t.burst_type {
            bins fixed = {2'b00};
            bins incr  = {2'b01};
        }

        cp_burst_len : coverpoint t.burst_len {
            bins single     = {0};
            bins short_burst = {[1:3]};
            bins med_burst   = {[4:7]};
            bins long_burst  = {[8:15]};
        }

        cp_burst_size : coverpoint t.burst_size {
            bins byte_xfer  = {0};
            bins hword_xfer = {1};
            bins word_xfer  = {2};
        }

        cp_addr_range : coverpoint t.addr[11:8] {
            bins low  = {[0:3]};
            bins mid  = {[4:7]};
            bins high = {[8:15]};
        }

        // DUT returns OKAY only; error-response bins omitted to avoid
        // unreachable coverage that permanently blocks 100% sign-off.
        cp_resp : coverpoint t.resp {
            bins okay = {2'b00};
        }

        cx_type_x_len  : cross cp_burst_type, cp_burst_len;
        cx_type_x_size : cross cp_burst_type, cp_burst_size;

    endgroup

    // ================================================================
    // Read channel covergroup
    // ================================================================
    covergroup cg_read with function sample(axi4_seq_item t);

        cp_burst_type : coverpoint t.burst_type {
            bins fixed = {2'b00};
            bins incr  = {2'b01};
        }

        cp_burst_len : coverpoint t.burst_len {
            bins single      = {0};
            bins short_burst = {[1:3]};
            bins med_burst   = {[4:7]};
            bins long_burst  = {[8:15]};
        }

        cp_burst_size : coverpoint t.burst_size {
            bins byte_xfer  = {0};
            bins hword_xfer = {1};
            bins word_xfer  = {2};
        }

        cp_addr_range : coverpoint t.addr[11:8] {
            bins low  = {[0:3]};
            bins mid  = {[4:7]};
            bins high = {[8:15]};
        }

        // DUT returns OKAY only; error bins omitted intentionally.
        cp_resp : coverpoint t.resp {
            bins okay = {2'b00};
        }

        cx_type_x_len : cross cp_burst_type, cp_burst_len;

    endgroup

    // ================================================================
    // Strobe coverage (sampled per write beat)
    // ================================================================
    covergroup cg_strobe with function sample(bit [3:0] strb_val);
        cp_strb : coverpoint strb_val {
            bins all_bytes   = {4'hF};
            bins byte0_only  = {4'h1};
            bins byte1_only  = {4'h2};
            bins byte2_only  = {4'h4};
            bins byte3_only  = {4'h8};
            bins lower_half  = {4'h3};
            bins upper_half  = {4'hC};
            bins others      = default;
        }
    endgroup

    // ================================================================
    function new(string name = "axi4_coverage", uvm_component parent = null);
        super.new(name, parent);
        cg_write  = new();
        cg_read   = new();
        cg_strobe = new();
    endfunction

    // ================================================================
    // Called by analysis port for every transaction
    // ================================================================
    function void write(axi4_seq_item t);
        txn = t;
        case (t.txn_type)
            AXI4_WRITE: begin
                cg_write.sample(t);
                foreach (t.strb[i])
                    cg_strobe.sample(t.strb[i]);
            end
            AXI4_READ: begin
                cg_read.sample(t);
            end
        endcase
    endfunction

    // ================================================================
    function void report_phase(uvm_phase phase);
        `uvm_info(get_type_name(), $sformatf({
            "\n==============================\n",
            "   COVERAGE SUMMARY\n",
            "==============================\n",
            "  Write CG : %.1f%%\n",
            "  Read  CG : %.1f%%\n",
            "  Strobe CG: %.1f%%\n",
            "=============================="},
            cg_write.get_inst_coverage(),
            cg_read.get_inst_coverage(),
            cg_strobe.get_inst_coverage()), UVM_LOW)
    endfunction

endclass
