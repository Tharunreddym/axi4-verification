//-----------------------------------------------------------------------------
// Module: axi4_assertions
// Description: 15+ SVA assertions enforcing AXI4 protocol rules.
//              Designed to be bound to the axi4_if interface instance.
//-----------------------------------------------------------------------------
module axi4_assertions #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter ID_WIDTH   = 4
)(
    input logic                    ACLK,
    input logic                    ARESETn,
    // Write Address Channel
    input logic [ID_WIDTH-1:0]     AWID,
    input logic [ADDR_WIDTH-1:0]   AWADDR,
    input logic [7:0]              AWLEN,
    input logic [2:0]              AWSIZE,
    input logic [1:0]              AWBURST,
    input logic                    AWVALID,
    input logic                    AWREADY,
    // Write Data Channel
    input logic [DATA_WIDTH-1:0]   WDATA,
    input logic [DATA_WIDTH/8-1:0] WSTRB,
    input logic                    WLAST,
    input logic                    WVALID,
    input logic                    WREADY,
    // Write Response Channel
    input logic [ID_WIDTH-1:0]     BID,
    input logic [1:0]              BRESP,
    input logic                    BVALID,
    input logic                    BREADY,
    // Read Address Channel
    input logic [ID_WIDTH-1:0]     ARID,
    input logic [ADDR_WIDTH-1:0]   ARADDR,
    input logic [7:0]              ARLEN,
    input logic [2:0]              ARSIZE,
    input logic [1:0]              ARBURST,
    input logic                    ARVALID,
    input logic                    ARREADY,
    // Read Data Channel
    input logic [ID_WIDTH-1:0]     RID,
    input logic [DATA_WIDTH-1:0]   RDATA,
    input logic [1:0]              RRESP,
    input logic                    RLAST,
    input logic                    RVALID,
    input logic                    RREADY
);

    // ====================================================================
    // Helper: default clocking & reset
    // ====================================================================
    default clocking cb @(posedge ACLK); endclocking
    default disable iff (!ARESETn);

    // ====================================================================
    // 1. AWVALID must not deassert until AWREADY handshake
    // ====================================================================
    property p_awvalid_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        AWVALID && !AWREADY |=> AWVALID;
    endproperty
    assert_awvalid_stable: assert property (p_awvalid_stable)
        else $error("SVA FAIL: AWVALID dropped before AWREADY handshake");

    // ====================================================================
    // 2. AWADDR must be stable while AWVALID is high and AWREADY is low
    // ====================================================================
    property p_awaddr_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        AWVALID && !AWREADY |=> $stable(AWADDR);
    endproperty
    assert_awaddr_stable: assert property (p_awaddr_stable)
        else $error("SVA FAIL: AWADDR changed while AWVALID high, AWREADY low");

    // ====================================================================
    // 3. AWLEN must be stable while AWVALID is high and AWREADY is low
    // ====================================================================
    property p_awlen_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        AWVALID && !AWREADY |=> $stable(AWLEN);
    endproperty
    assert_awlen_stable: assert property (p_awlen_stable)
        else $error("SVA FAIL: AWLEN changed while AWVALID high, AWREADY low");

    // ====================================================================
    // 4. AWBURST must be stable while AWVALID is high and AWREADY is low
    // ====================================================================
    property p_awburst_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        AWVALID && !AWREADY |=> $stable(AWBURST);
    endproperty
    assert_awburst_stable: assert property (p_awburst_stable)
        else $error("SVA FAIL: AWBURST changed while AWVALID high, AWREADY low");

    // ====================================================================
    // 5. WVALID must not deassert until WREADY handshake
    // ====================================================================
    property p_wvalid_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        WVALID && !WREADY |=> WVALID;
    endproperty
    assert_wvalid_stable: assert property (p_wvalid_stable)
        else $error("SVA FAIL: WVALID dropped before WREADY handshake");

    // ====================================================================
    // 6. WDATA must be stable while WVALID is high and WREADY is low
    // ====================================================================
    property p_wdata_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        WVALID && !WREADY |=> $stable(WDATA);
    endproperty
    assert_wdata_stable: assert property (p_wdata_stable)
        else $error("SVA FAIL: WDATA changed while WVALID high, WREADY low");

    // ====================================================================
    // 7. WSTRB must be stable while WVALID is high and WREADY is low
    // ====================================================================
    property p_wstrb_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        WVALID && !WREADY |=> $stable(WSTRB);
    endproperty
    assert_wstrb_stable: assert property (p_wstrb_stable)
        else $error("SVA FAIL: WSTRB changed while WVALID high, WREADY low");

    // ====================================================================
    // 8. WLAST must be stable while WVALID is high and WREADY is low
    // ====================================================================
    property p_wlast_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        WVALID && !WREADY |=> $stable(WLAST);
    endproperty
    assert_wlast_stable: assert property (p_wlast_stable)
        else $error("SVA FAIL: WLAST changed while WVALID high, WREADY low");

    // ====================================================================
    // 9. BVALID must not deassert until BREADY handshake
    // ====================================================================
    property p_bvalid_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        BVALID && !BREADY |=> BVALID;
    endproperty
    assert_bvalid_stable: assert property (p_bvalid_stable)
        else $error("SVA FAIL: BVALID dropped before BREADY handshake");

    // ====================================================================
    // 10. BRESP must be stable while BVALID is high and BREADY is low
    // ====================================================================
    property p_bresp_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        BVALID && !BREADY |=> $stable(BRESP);
    endproperty
    assert_bresp_stable: assert property (p_bresp_stable)
        else $error("SVA FAIL: BRESP changed while BVALID high, BREADY low");

    // ====================================================================
    // 11. ARVALID must not deassert until ARREADY handshake
    // ====================================================================
    property p_arvalid_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        ARVALID && !ARREADY |=> ARVALID;
    endproperty
    assert_arvalid_stable: assert property (p_arvalid_stable)
        else $error("SVA FAIL: ARVALID dropped before ARREADY handshake");

    // ====================================================================
    // 12. ARADDR must be stable while ARVALID is high and ARREADY is low
    // ====================================================================
    property p_araddr_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        ARVALID && !ARREADY |=> $stable(ARADDR);
    endproperty
    assert_araddr_stable: assert property (p_araddr_stable)
        else $error("SVA FAIL: ARADDR changed while ARVALID high, ARREADY low");

    // ====================================================================
    // 13. RVALID must not deassert until RREADY handshake
    // ====================================================================
    property p_rvalid_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        RVALID && !RREADY |=> RVALID;
    endproperty
    assert_rvalid_stable: assert property (p_rvalid_stable)
        else $error("SVA FAIL: RVALID dropped before RREADY handshake");

    // ====================================================================
    // 14. RDATA must be stable while RVALID is high and RREADY is low
    // ====================================================================
    property p_rdata_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        RVALID && !RREADY |=> $stable(RDATA);
    endproperty
    assert_rdata_stable: assert property (p_rdata_stable)
        else $error("SVA FAIL: RDATA changed while RVALID high, RREADY low");

    // ====================================================================
    // 15. RLAST must be stable while RVALID is high and RREADY is low
    // ====================================================================
    property p_rlast_stable;
        @(posedge ACLK) disable iff (!ARESETn)
        RVALID && !RREADY |=> $stable(RLAST);
    endproperty
    assert_rlast_stable: assert property (p_rlast_stable)
        else $error("SVA FAIL: RLAST changed while RVALID high, RREADY low");

    // ====================================================================
    // Reset behavior checks for VALID signals
    // ====================================================================
    property p_awvalid_reset;
        @(posedge ACLK)
        $rose(ARESETn) |-> !AWVALID;
    endproperty
    assert_awvalid_reset: assert property (p_awvalid_reset)
        else $error("SVA FAIL: AWVALID not low after reset");

    property p_wvalid_reset;
        @(posedge ACLK)
        $rose(ARESETn) |-> !WVALID;
    endproperty
    assert_wvalid_reset: assert property (p_wvalid_reset)
        else $error("SVA FAIL: WVALID not low after reset");

    property p_arvalid_reset;
        @(posedge ACLK)
        $rose(ARESETn) |-> !ARVALID;
    endproperty
    assert_arvalid_reset: assert property (p_arvalid_reset)
        else $error("SVA FAIL: ARVALID not low after reset");

    // ====================================================================
    // Write response must not appear without a prior write address
    // (BVALID should only assert after an AWVALID/AWREADY handshake)
    // ====================================================================
    // Tracked via a counter for outstanding writes
    int unsigned aw_outstanding;

    always_ff @(posedge ACLK or negedge ARESETn) begin
        if (!ARESETn)
            aw_outstanding <= 0;
        else begin
            case ({AWVALID && AWREADY, BVALID && BREADY})
                2'b10:   aw_outstanding <= aw_outstanding + 1;
                2'b01:   aw_outstanding <= aw_outstanding - 1;
                default: ; // 2'b11 or 2'b00: no net change
            endcase
        end
    end

    property p_bresp_after_aw;
        @(posedge ACLK) disable iff (!ARESETn)
        BVALID |-> (aw_outstanding > 0);
    endproperty
    assert_bresp_after_aw: assert property (p_bresp_after_aw)
        else $error("SVA FAIL: BVALID asserted without outstanding write address");

    // ====================================================================
    // Coverage properties (cover directives for functional coverage)
    // ====================================================================
    cover_aw_handshake: cover property (@(posedge ACLK) AWVALID && AWREADY);
    cover_w_handshake:  cover property (@(posedge ACLK) WVALID  && WREADY);
    cover_b_handshake:  cover property (@(posedge ACLK) BVALID  && BREADY);
    cover_ar_handshake: cover property (@(posedge ACLK) ARVALID && ARREADY);
    cover_r_handshake:  cover property (@(posedge ACLK) RVALID  && RREADY);
    cover_wlast_beat:   cover property (@(posedge ACLK) WVALID  && WREADY && WLAST);
    cover_rlast_beat:   cover property (@(posedge ACLK) RVALID  && RREADY && RLAST);

endmodule
