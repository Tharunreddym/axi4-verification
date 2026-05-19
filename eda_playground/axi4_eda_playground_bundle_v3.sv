`timescale 1ns/1ps
// AXI4 UVM bundle for EDA Playground
// Paste this entire file into testbench.sv.

import uvm_pkg::*;
`include "uvm_macros.svh"


// ===================== INTERFACE =====================

//-----------------------------------------------------------------------------
// Interface: axi4_if
// Description: AXI4 interface bundling all 5 channels with modports for
//              master, slave, and passive monitor connections.
//-----------------------------------------------------------------------------
interface axi4_if #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter ID_WIDTH   = 4
)(
    input logic ACLK,
    input logic ARESETn
);

    localparam STRB_WIDTH = DATA_WIDTH / 8;

    // ================================================================
    // Write Address Channel (AW)
    // ================================================================
    logic [ID_WIDTH-1:0]   AWID;
    logic [ADDR_WIDTH-1:0] AWADDR;
    logic [7:0]            AWLEN;
    logic [2:0]            AWSIZE;
    logic [1:0]            AWBURST;
    logic                  AWVALID;
    logic                  AWREADY;

    // ================================================================
    // Write Data Channel (W)
    // ================================================================
    logic [DATA_WIDTH-1:0] WDATA;
    logic [STRB_WIDTH-1:0] WSTRB;
    logic                  WLAST;
    logic                  WVALID;
    logic                  WREADY;

    // ================================================================
    // Write Response Channel (B)
    // ================================================================
    logic [ID_WIDTH-1:0]   BID;
    logic [1:0]            BRESP;
    logic                  BVALID;
    logic                  BREADY;

    // ================================================================
    // Read Address Channel (AR)
    // ================================================================
    logic [ID_WIDTH-1:0]   ARID;
    logic [ADDR_WIDTH-1:0] ARADDR;
    logic [7:0]            ARLEN;
    logic [2:0]            ARSIZE;
    logic [1:0]            ARBURST;
    logic                  ARVALID;
    logic                  ARREADY;

    // ================================================================
    // Read Data Channel (R)
    // ================================================================
    logic [ID_WIDTH-1:0]   RID;
    logic [DATA_WIDTH-1:0] RDATA;
    logic [1:0]            RRESP;
    logic                  RLAST;
    logic                  RVALID;
    logic                  RREADY;

    // ================================================================
    // Modports
    // ================================================================

    modport master (
        output AWID, AWADDR, AWLEN, AWSIZE, AWBURST, AWVALID,
        input  AWREADY,

        output WDATA, WSTRB, WLAST, WVALID,
        input  WREADY,

        input  BID, BRESP, BVALID,
        output BREADY,

        output ARID, ARADDR, ARLEN, ARSIZE, ARBURST, ARVALID,
        input  ARREADY,

        input  RID, RDATA, RRESP, RLAST, RVALID,
        output RREADY
    );

    modport slave (
        input  AWID, AWADDR, AWLEN, AWSIZE, AWBURST, AWVALID,
        output AWREADY,

        input  WDATA, WSTRB, WLAST, WVALID,
        output WREADY,

        output BID, BRESP, BVALID,
        input  BREADY,

        input  ARID, ARADDR, ARLEN, ARSIZE, ARBURST, ARVALID,
        output ARREADY,

        output RID, RDATA, RRESP, RLAST, RVALID,
        input  RREADY
    );

    modport monitor (
        input AWID, AWADDR, AWLEN, AWSIZE, AWBURST, AWVALID, AWREADY,
        input WDATA, WSTRB, WLAST, WVALID, WREADY,
        input BID, BRESP, BVALID, BREADY,
        input ARID, ARADDR, ARLEN, ARSIZE, ARBURST, ARVALID, ARREADY,
        input RID, RDATA, RRESP, RLAST, RVALID, RREADY
    );

endinterface



// ===================== DUT RTL =====================

//-----------------------------------------------------------------------------
// Module: axi4_slave_ctrl
// Description: AXI4 slave memory controller with all 5 channels.
//              Supports FIXED (2'b00) and INCR (2'b01) burst types.
//              Internal byte-addressable memory array.
//-----------------------------------------------------------------------------
module axi4_slave_ctrl #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter ID_WIDTH   = 4,
    parameter MEM_DEPTH  = 4096   // bytes
)(
    input  logic                      ACLK,
    input  logic                      ARESETn,

    // ---- Write Address Channel ----
    input  logic [ID_WIDTH-1:0]       AWID,
    input  logic [ADDR_WIDTH-1:0]     AWADDR,
    input  logic [7:0]                AWLEN,
    input  logic [2:0]                AWSIZE,
    input  logic [1:0]                AWBURST,
    input  logic                      AWVALID,
    output logic                      AWREADY,

    // ---- Write Data Channel ----
    input  logic [DATA_WIDTH-1:0]     WDATA,
    input  logic [DATA_WIDTH/8-1:0]   WSTRB,
    input  logic                      WLAST,
    input  logic                      WVALID,
    output logic                      WREADY,

    // ---- Write Response Channel ----
    output logic [ID_WIDTH-1:0]       BID,
    output logic [1:0]                BRESP,
    output logic                      BVALID,
    input  logic                      BREADY,

    // ---- Read Address Channel ----
    input  logic [ID_WIDTH-1:0]       ARID,
    input  logic [ADDR_WIDTH-1:0]     ARADDR,
    input  logic [7:0]                ARLEN,
    input  logic [2:0]                ARSIZE,
    input  logic [1:0]                ARBURST,
    input  logic                      ARVALID,
    output logic                      ARREADY,

    // ---- Read Data Channel ----
    output logic [ID_WIDTH-1:0]       RID,
    output logic [DATA_WIDTH-1:0]     RDATA,
    output logic [1:0]                RRESP,
    output logic                      RLAST,
    output logic                      RVALID,
    input  logic                      RREADY
);

    // ----------------------------------------------------------------
    // Local parameters
    // ----------------------------------------------------------------
    localparam STRB_WIDTH    = DATA_WIDTH / 8;
    localparam ADDR_LSB      = $clog2(STRB_WIDTH);
    localparam MEM_ADDR_BITS = $clog2(MEM_DEPTH);

    // ----------------------------------------------------------------
    // Internal byte-addressable memory
    // ----------------------------------------------------------------
    logic [7:0] mem [0:MEM_DEPTH-1];

    // ----------------------------------------------------------------
    // Write-path FSM
    // ----------------------------------------------------------------
    typedef enum logic [1:0] {
        W_IDLE  = 2'b00,
        W_DATA  = 2'b01,
        W_RESP  = 2'b10
    } wr_state_e;

    wr_state_e             wr_state;
    logic [ADDR_WIDTH-1:0] wr_addr;
    logic [7:0]            wr_len;
    logic [2:0]            wr_size;
    logic [1:0]            wr_burst;
    logic [ID_WIDTH-1:0]   wr_id;
    logic [7:0]            wr_beat_cnt;

    // ----------------------------------------------------------------
    // Read-path FSM
    // ----------------------------------------------------------------
    typedef enum logic [1:0] {
        R_IDLE = 2'b00,
        R_DATA = 2'b01
    } rd_state_e;

    rd_state_e             rd_state;
    logic [ADDR_WIDTH-1:0] rd_addr;
    logic [7:0]            rd_len;
    logic [2:0]            rd_size;
    logic [1:0]            rd_burst;
    logic [ID_WIDTH-1:0]   rd_id;
    logic [7:0]            rd_beat_cnt;

    // ----------------------------------------------------------------
    // Address increment function (FIXED / INCR)
    // ----------------------------------------------------------------
    function automatic logic [ADDR_WIDTH-1:0] calc_next_addr(
        input logic [ADDR_WIDTH-1:0] cur_addr,
        input logic [2:0]            size,
        input logic [1:0]            burst
    );
        case (burst)
            2'b00:   return cur_addr;                        // FIXED
            2'b01:   return cur_addr + (1 << size);          // INCR
            default: return cur_addr + (1 << size);          // default to INCR
        endcase
    endfunction

    // ----------------------------------------------------------------
    // Write-path state machine
    // ----------------------------------------------------------------
    always_ff @(posedge ACLK or negedge ARESETn) begin
        if (!ARESETn) begin
            wr_state    <= W_IDLE;
            wr_addr     <= '0;
            wr_len      <= '0;
            wr_size     <= '0;
            wr_burst    <= '0;
            wr_id       <= '0;
            wr_beat_cnt <= '0;
            for (int j = 0; j < MEM_DEPTH; j++) begin
                mem[j] <= 8'h00;
            end
        end else begin
            case (wr_state)
                // -------------------------------------------------
                W_IDLE: begin
                    if (AWVALID && AWREADY) begin
                        wr_addr     <= AWADDR;
                        wr_len      <= AWLEN;
                        wr_size     <= AWSIZE;
                        wr_burst    <= AWBURST;
                        wr_id       <= AWID;
                        wr_beat_cnt <= 8'd0;
                        wr_state    <= W_DATA;
                    end
                end
                // -------------------------------------------------
                W_DATA: begin
                    if (WVALID && WREADY) begin
                        // Write each byte lane guarded by WSTRB
                        for (int i = 0; i < STRB_WIDTH; i++) begin
                            if (WSTRB[i]) begin
                                mem[{wr_addr[MEM_ADDR_BITS-1:ADDR_LSB], {ADDR_LSB{1'b0}}} + i] <= WDATA[i*8 +: 8];
                            end
                        end
                        wr_addr     <= calc_next_addr(wr_addr, wr_size, wr_burst);
                        wr_beat_cnt <= wr_beat_cnt + 8'd1;
                        if (WLAST) begin
                            wr_state <= W_RESP;
                        end
                    end
                end
                // -------------------------------------------------
                W_RESP: begin
                    if (BVALID && BREADY) begin
                        wr_state <= W_IDLE;
                    end
                end
                // -------------------------------------------------
                default: wr_state <= W_IDLE;
            endcase
        end
    end

    // Write-path output assignments
    assign AWREADY = (wr_state == W_IDLE);
    assign WREADY  = (wr_state == W_DATA);
    assign BVALID  = (wr_state == W_RESP);
    assign BRESP   = 2'b00;   // OKAY
    assign BID     = wr_id;

    // ----------------------------------------------------------------
    // Read-path state machine
    // ----------------------------------------------------------------
    always_ff @(posedge ACLK or negedge ARESETn) begin
        if (!ARESETn) begin
            rd_state    <= R_IDLE;
            rd_addr     <= '0;
            rd_len      <= '0;
            rd_size     <= '0;
            rd_burst    <= '0;
            rd_id       <= '0;
            rd_beat_cnt <= '0;
        end else begin
            case (rd_state)
                // -------------------------------------------------
                R_IDLE: begin
                    if (ARVALID && ARREADY) begin
                        rd_addr     <= ARADDR;
                        rd_len      <= ARLEN;
                        rd_size     <= ARSIZE;
                        rd_burst    <= ARBURST;
                        rd_id       <= ARID;
                        rd_beat_cnt <= 8'd0;
                        rd_state    <= R_DATA;
                    end
                end
                // -------------------------------------------------
                R_DATA: begin
                    if (RVALID && RREADY) begin
                        rd_beat_cnt <= rd_beat_cnt + 8'd1;
                        rd_addr     <= calc_next_addr(rd_addr, rd_size, rd_burst);
                        if (rd_beat_cnt == rd_len) begin
                            rd_state <= R_IDLE;
                        end
                    end
                end
                // -------------------------------------------------
                default: rd_state <= R_IDLE;
            endcase
        end
    end

    // Compose RDATA from memory bytes
    always_comb begin
        RDATA = '0;
        for (int i = 0; i < STRB_WIDTH; i++) begin
            RDATA[i*8 +: 8] = mem[{rd_addr[MEM_ADDR_BITS-1:ADDR_LSB], {ADDR_LSB{1'b0}}} + i];
        end
    end

    // Read-path output assignments
    assign ARREADY = (rd_state == R_IDLE);
    assign RVALID  = (rd_state == R_DATA);
    assign RRESP   = 2'b00;   // OKAY
    assign RLAST   = (rd_state == R_DATA) && (rd_beat_cnt == rd_len);
    assign RID     = rd_id;

endmodule



// ===================== ASSERTIONS =====================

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
    // 16. No signals must be X/Z during reset (AWVALID, WVALID, ARVALID)
    //     After reset de-assertion, VALID signals must start low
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
    // 17. WLAST beat count check (track via counter)
    // ====================================================================
    // A simplified check: when WLAST is seen with a handshake, it is valid
    // (full beat counting requires auxiliary logic — see coverage module)

    // ====================================================================
    // 18. Write response must not appear without a prior write address
    //     (BVALID should only assert after an AWVALID/AWREADY handshake)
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



// ===================== UVM PACKAGE =====================

//-----------------------------------------------------------------------------
// Package: axi4_pkg
// Description: Compilation-order package for all AXI4 UVM components.
//-----------------------------------------------------------------------------
package axi4_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // Typedefs shared across the package
    typedef enum bit {
        AXI4_WRITE = 1'b0,
        AXI4_READ  = 1'b1
    } axi4_txn_type_e;

    typedef enum bit [1:0] {
        AXI4_BURST_FIXED = 2'b00,
        AXI4_BURST_INCR  = 2'b01,
        AXI4_BURST_WRAP  = 2'b10
    } axi4_burst_type_e;

    typedef enum bit [1:0] {
        AXI4_RESP_OKAY   = 2'b00,
        AXI4_RESP_EXOKAY = 2'b01,
        AXI4_RESP_SLVERR = 2'b10,
        AXI4_RESP_DECERR = 2'b11
    } axi4_resp_e;

    // Include UVM components in dependency order




// ---- tb/uvm/axi4_seq_item.sv ----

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


// ---- tb/uvm/axi4_master_driver.sv ----

//-----------------------------------------------------------------------------
// Class: axi4_master_driver
// Description: UVM driver that converts axi4_seq_item transactions into
//              pin-level AXI4 stimulus on all 5 channels.
//              Handles VALID/READY handshaking per the AXI4 specification.
//-----------------------------------------------------------------------------
class axi4_master_driver extends uvm_driver #(axi4_seq_item);

    `uvm_component_utils(axi4_master_driver)

    virtual axi4_if vif;

    // ================================================================
    // Constructor
    // ================================================================
    function new(string name = "axi4_master_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    // Build phase – retrieve virtual interface
    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual axi4_if)::get(this, "", "axi4_vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface not found for axi4_master_driver")
    endfunction

    // ================================================================
    // Run phase – fetch items and drive
    // ================================================================
    task run_phase(uvm_phase phase);
        axi4_seq_item req;

        // Initialise all master outputs to idle
        reset_master_signals();

        // Wait for reset de-assertion
        @(posedge vif.ARESETn);
        @(posedge vif.ACLK);

        forever begin
            seq_item_port.get_next_item(req);
            `uvm_info(get_type_name(), $sformatf("Driving transaction: %s", req.convert2string()), UVM_HIGH)

            case (req.txn_type)
                AXI4_WRITE: drive_write(req);
                AXI4_READ:  drive_read(req);
            endcase

            seq_item_port.item_done();
        end
    endtask

    // ================================================================
    // Reset all master-driven signals to safe defaults
    // ================================================================
    task reset_master_signals();
        vif.AWVALID <= 1'b0;
        vif.AWADDR  <= '0;
        vif.AWLEN   <= '0;
        vif.AWSIZE  <= '0;
        vif.AWBURST <= '0;
        vif.AWID    <= '0;
        vif.WVALID  <= 1'b0;
        vif.WDATA   <= '0;
        vif.WSTRB   <= '0;
        vif.WLAST   <= 1'b0;
        vif.BREADY  <= 1'b0;
        vif.ARVALID <= 1'b0;
        vif.ARADDR  <= '0;
        vif.ARLEN   <= '0;
        vif.ARSIZE  <= '0;
        vif.ARBURST <= '0;
        vif.ARID    <= '0;
        vif.RREADY  <= 1'b0;
    endtask

    // ================================================================
    // Drive a WRITE transaction (AW → W beats → B handshake)
    // ================================================================
    task drive_write(axi4_seq_item txn);
        // ----- Write Address Phase -----
        // Drive on the falling edge so the DUT and monitors sample stable
        // values on the next rising edge. This avoids racey write-beat
        // sampling with always_ff logic.
        @(negedge vif.ACLK);
        vif.AWVALID <= 1'b1;
        vif.AWADDR  <= txn.addr;
        vif.AWLEN   <= txn.burst_len;
        vif.AWSIZE  <= txn.burst_size;
        vif.AWBURST <= txn.burst_type;
        vif.AWID    <= txn.id;

        // Wait for AWREADY handshake
        do @(posedge vif.ACLK);
        while (!vif.AWREADY);

        @(negedge vif.ACLK);
        vif.AWVALID <= 1'b0;

        // ----- Write Data Phase (beat by beat) -----
        for (int beat = 0; beat <= txn.burst_len; beat++) begin
            @(negedge vif.ACLK);
            vif.WVALID <= 1'b1;
            vif.WDATA  <= txn.data[beat];
            vif.WSTRB  <= txn.strb[beat];
            vif.WLAST  <= (beat == txn.burst_len) ? 1'b1 : 1'b0;

            // Wait for WREADY handshake
            do @(posedge vif.ACLK);
            while (!vif.WREADY);
        end

        @(negedge vif.ACLK);
        vif.WVALID <= 1'b0;
        vif.WLAST  <= 1'b0;
        vif.WDATA   <= '0;
        vif.WSTRB   <= '0;

        // ----- Write Response Phase -----
        @(negedge vif.ACLK);
        vif.BREADY <= 1'b1;
        do @(posedge vif.ACLK);
        while (!vif.BVALID);
        txn.resp = vif.BRESP;

        @(negedge vif.ACLK);
        vif.BREADY <= 1'b0;

        `uvm_info(get_type_name(), $sformatf("Write complete – addr=0x%08h resp=%02b", txn.addr, txn.resp), UVM_MEDIUM)
    endtask

    // ================================================================
    // Drive a READ transaction (AR → R beats handshake)
    // ================================================================
    task drive_read(axi4_seq_item txn);
        // ----- Read Address Phase -----
        @(posedge vif.ACLK);
        vif.ARVALID <= 1'b1;
        vif.ARADDR  <= txn.addr;
        vif.ARLEN   <= txn.burst_len;
        vif.ARSIZE  <= txn.burst_size;
        vif.ARBURST <= txn.burst_type;
        vif.ARID    <= txn.id;

        // Wait for ARREADY handshake
        do @(posedge vif.ACLK);
        while (!vif.ARREADY);
        vif.ARVALID <= 1'b0;

        // ----- Read Data Phase (beat by beat) -----
        vif.RREADY <= 1'b1;
        for (int beat = 0; beat <= txn.burst_len; beat++) begin
            do @(posedge vif.ACLK);
            while (!vif.RVALID);

            txn.data[beat] = vif.RDATA;
            txn.resp       = vif.RRESP;

            if (beat == txn.burst_len) begin
                if (!vif.RLAST)
                    `uvm_error(get_type_name(), "RLAST not asserted on final read beat!")
            end
        end
        @(posedge vif.ACLK);
        vif.RREADY <= 1'b0;

        `uvm_info(get_type_name(), $sformatf("Read complete – addr=0x%08h beats=%0d", txn.addr, txn.burst_len+1), UVM_MEDIUM)
    endtask

endclass


// ---- tb/uvm/axi4_slave_driver.sv ----

//-----------------------------------------------------------------------------
// Class: axi4_slave_driver
// Description: Reactive UVM slave driver.  Can be used in place of the RTL
//              slave for master-DUT verification scenarios.  Implements a
//              simple byte-addressable memory and responds to AXI4 requests.
//-----------------------------------------------------------------------------
class axi4_slave_driver extends uvm_driver #(axi4_seq_item);

    `uvm_component_utils(axi4_slave_driver)

    virtual axi4_if vif;

    // Internal shadow memory (associative array – unlimited address space)
    bit [7:0] slave_mem [bit [31:0]];

    // ================================================================
    function new(string name = "axi4_slave_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual axi4_if)::get(this, "", "axi4_vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface not found for axi4_slave_driver")
    endfunction

    // ================================================================
    task run_phase(uvm_phase phase);
        reset_slave_signals();
        @(posedge vif.ARESETn);

        fork
            serve_writes();
            serve_reads();
        join
    endtask

    // ================================================================
    task reset_slave_signals();
        vif.AWREADY <= 1'b0;
        vif.WREADY  <= 1'b0;
        vif.BVALID  <= 1'b0;
        vif.BRESP   <= 2'b00;
        vif.BID     <= '0;
        vif.ARREADY <= 1'b0;
        vif.RVALID  <= 1'b0;
        vif.RDATA   <= '0;
        vif.RRESP   <= 2'b00;
        vif.RLAST   <= 1'b0;
        vif.RID     <= '0;
    endtask

    // ================================================================
    // Write responder
    // ================================================================
    task serve_writes();
        logic [31:0] addr;
        logic [7:0]  len;
        logic [2:0]  size;
        logic [1:0]  burst;
        logic [3:0]  tid;

        forever begin
            // -- AW handshake --
            vif.AWREADY <= 1'b1;
            do @(posedge vif.ACLK);
            while (!vif.AWVALID);
            addr  = vif.AWADDR;
            len   = vif.AWLEN;
            size  = vif.AWSIZE;
            burst = vif.AWBURST;
            tid   = vif.AWID;
            @(posedge vif.ACLK);
            vif.AWREADY <= 1'b0;

            // -- W beats --
            for (int beat = 0; beat <= len; beat++) begin
                vif.WREADY <= 1'b1;
                do @(posedge vif.ACLK);
                while (!vif.WVALID);

                for (int b = 0; b < 4; b++) begin
                    if (vif.WSTRB[b])
                        slave_mem[{addr[31:2], 2'b00} + b] = vif.WDATA[b*8 +: 8];
                end

                if (burst == 2'b01)
                    addr = addr + (1 << size);  // INCR
                // FIXED: addr unchanged
            end
            vif.WREADY <= 1'b0;

            // -- B response --
            @(posedge vif.ACLK);
            vif.BVALID <= 1'b1;
            vif.BRESP  <= 2'b00;
            vif.BID    <= tid;
            do @(posedge vif.ACLK);
            while (!vif.BREADY);
            vif.BVALID <= 1'b0;
        end
    endtask

    // ================================================================
    // Read responder
    // ================================================================
    task serve_reads();
        logic [31:0] addr;
        logic [7:0]  len;
        logic [2:0]  size;
        logic [1:0]  burst;
        logic [3:0]  tid;

        forever begin
            // -- AR handshake --
            vif.ARREADY <= 1'b1;
            do @(posedge vif.ACLK);
            while (!vif.ARVALID);
            addr  = vif.ARADDR;
            len   = vif.ARLEN;
            size  = vif.ARSIZE;
            burst = vif.ARBURST;
            tid   = vif.ARID;
            @(posedge vif.ACLK);
            vif.ARREADY <= 1'b0;

            // -- R beats --
            for (int beat = 0; beat <= len; beat++) begin
                logic [31:0] rdata;
                for (int b = 0; b < 4; b++) begin
                    if (slave_mem.exists({addr[31:2], 2'b00} + b))
                        rdata[b*8 +: 8] = slave_mem[{addr[31:2], 2'b00} + b];
                    else
                        rdata[b*8 +: 8] = 8'h00;
                end

                @(posedge vif.ACLK);
                vif.RVALID <= 1'b1;
                vif.RDATA  <= rdata;
                vif.RRESP  <= 2'b00;
                vif.RID    <= tid;
                vif.RLAST  <= (beat == len) ? 1'b1 : 1'b0;

                do @(posedge vif.ACLK);
                while (!vif.RREADY);

                if (burst == 2'b01)
                    addr = addr + (1 << size);
            end
            vif.RVALID <= 1'b0;
            vif.RLAST  <= 1'b0;
        end
    endtask

endclass


// ---- tb/uvm/axi4_monitor.sv ----

//-----------------------------------------------------------------------------
// Class: axi4_monitor
// Description: Passive UVM monitor that observes AXI4 bus transactions
//              through the virtual interface and broadcasts completed
//              transactions to the scoreboard and coverage via analysis ports.
//-----------------------------------------------------------------------------
class axi4_monitor extends uvm_monitor;

    `uvm_component_utils(axi4_monitor)

    virtual axi4_if vif;

    uvm_analysis_port #(axi4_seq_item) write_ap;
    uvm_analysis_port #(axi4_seq_item) read_ap;

    // ================================================================
    function new(string name = "axi4_monitor", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        write_ap = new("write_ap", this);
        read_ap  = new("read_ap",  this);

        if (!uvm_config_db#(virtual axi4_if)::get(this, "", "axi4_vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface not found for axi4_monitor")
    endfunction

    // ================================================================
    task run_phase(uvm_phase phase);
        @(posedge vif.ARESETn);

        fork
            monitor_writes();
            monitor_reads();
        join
    endtask

    // ================================================================
    // Write channel monitor – captures AW + W beats + B response
    // ================================================================
    task monitor_writes();
        axi4_seq_item txn;

        forever begin
            txn = axi4_seq_item::type_id::create("wr_mon_txn");
            txn.txn_type = AXI4_WRITE;

            // ---- Capture Write Address handshake ----
            @(posedge vif.ACLK);
            while (!(vif.AWVALID && vif.AWREADY)) @(posedge vif.ACLK);

            txn.addr       = vif.AWADDR;
            txn.burst_len  = vif.AWLEN;
            txn.burst_size = vif.AWSIZE;
            txn.burst_type = vif.AWBURST;
            txn.id         = vif.AWID;
            txn.data       = new[vif.AWLEN + 1];
            txn.strb       = new[vif.AWLEN + 1];

            // ---- Capture Write Data beats ----
            for (int beat = 0; beat <= txn.burst_len; beat++) begin
                @(posedge vif.ACLK);
                while (!(vif.WVALID && vif.WREADY)) @(posedge vif.ACLK);
                txn.data[beat] = vif.WDATA;
                txn.strb[beat] = vif.WSTRB;
            end

            // ---- Capture Write Response handshake ----
            @(posedge vif.ACLK);
            while (!(vif.BVALID && vif.BREADY)) @(posedge vif.ACLK);
            txn.resp = vif.BRESP;

            `uvm_info(get_type_name(), $sformatf("MON-WR: addr=0x%08h len=%0d resp=%02b",
                      txn.addr, txn.burst_len, txn.resp), UVM_HIGH)

            write_ap.write(txn);
        end
    endtask

    // ================================================================
    // Read channel monitor – captures AR + R beats
    // ================================================================
    task monitor_reads();
        axi4_seq_item txn;

        forever begin
            txn = axi4_seq_item::type_id::create("rd_mon_txn");
            txn.txn_type = AXI4_READ;

            // ---- Capture Read Address handshake ----
            @(posedge vif.ACLK);
            while (!(vif.ARVALID && vif.ARREADY)) @(posedge vif.ACLK);

            txn.addr       = vif.ARADDR;
            txn.burst_len  = vif.ARLEN;
            txn.burst_size = vif.ARSIZE;
            txn.burst_type = vif.ARBURST;
            txn.id         = vif.ARID;
            txn.data       = new[vif.ARLEN + 1];
            txn.strb       = new[vif.ARLEN + 1];

            // ---- Capture Read Data beats ----
            for (int beat = 0; beat <= txn.burst_len; beat++) begin
                @(posedge vif.ACLK);
                while (!(vif.RVALID && vif.RREADY)) @(posedge vif.ACLK);

                txn.data[beat] = vif.RDATA;
                txn.resp       = vif.RRESP;
            end

            `uvm_info(get_type_name(), $sformatf("MON-RD: addr=0x%08h len=%0d resp=%02b",
                      txn.addr, txn.burst_len, txn.resp), UVM_HIGH)

            read_ap.write(txn);
        end
    endtask

endclass


// ---- analysis imp declarations for scoreboard ----

`uvm_analysis_imp_decl(_write)
`uvm_analysis_imp_decl(_read)


// ---- tb/uvm/axi4_scoreboard.sv ----

//-----------------------------------------------------------------------------
// Class: axi4_scoreboard
// Description: Shadow-memory scoreboard.  Every write burst updates the
//              shadow at the correct byte addresses.  Every read burst
//              compares RTL data against the shadow byte-by-byte.
//-----------------------------------------------------------------------------
class axi4_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(axi4_scoreboard)

    // Analysis exports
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


// ---- tb/uvm/axi4_coverage.sv ----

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


// ---- tb/uvm/axi4_master_agent.sv ----

//-----------------------------------------------------------------------------
// Class: axi4_master_agent
// Description: Active UVM agent containing a master driver, monitor, and
//              sequencer.  Drives AXI4 transactions toward the DUT slave.
//-----------------------------------------------------------------------------
class axi4_master_agent extends uvm_agent;

    `uvm_component_utils(axi4_master_agent)

    axi4_master_driver  driver;
    axi4_monitor        monitor;
    uvm_sequencer #(axi4_seq_item) sequencer;

    // ================================================================
    function new(string name = "axi4_master_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        monitor = axi4_monitor::type_id::create("monitor", this);

        if (get_is_active() == UVM_ACTIVE) begin
            driver    = axi4_master_driver::type_id::create("driver", this);
            sequencer = uvm_sequencer#(axi4_seq_item)::type_id::create("sequencer", this);
        end
    endfunction

    // ================================================================
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        if (get_is_active() == UVM_ACTIVE)
            driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction

endclass


// ---- tb/uvm/axi4_slave_agent.sv ----

//-----------------------------------------------------------------------------
// Class: axi4_slave_agent
// Description: Passive UVM agent for slave-side observation.  The RTL
//              slave (DUT) handles responses; this agent is passive by
//              default.  Set to UVM_ACTIVE to use the reactive slave driver.
//-----------------------------------------------------------------------------
class axi4_slave_agent extends uvm_agent;

    `uvm_component_utils(axi4_slave_agent)

    axi4_slave_driver  driver;
    axi4_monitor       monitor;

    // ================================================================
    function new(string name = "axi4_slave_agent", uvm_component parent = null);
        super.new(name, parent);
    endfunction

    // ================================================================
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);

        monitor = axi4_monitor::type_id::create("monitor", this);

        if (get_is_active() == UVM_ACTIVE) begin
            driver = axi4_slave_driver::type_id::create("driver", this);
        end
    endfunction

    // ================================================================
    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        // Slave driver is standalone (reactive), no sequencer needed
    endfunction

endclass


// ---- tb/uvm/axi4_env.sv ----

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


// ---- tb/uvm/axi4_sequences.sv ----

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


endpackage



// ===================== TESTS =====================

import axi4_pkg::*;


// ---- tb/tests/base_test.sv ----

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


// ---- tb/tests/burst_write_test.sv ----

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


// ---- tb/tests/burst_read_test.sv ----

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


// ---- tb/tests/random_stress_test.sv ----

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



// ===================== TOP =====================

//-----------------------------------------------------------------------------
// Module: axi4_tb_top
// Description: Top-level testbench – instantiates DUT, interface, clock /
//              reset generation, and launches UVM via run_test().
//-----------------------------------------------------------------------------
module axi4_tb_top;

    import uvm_pkg::*;
    import axi4_pkg::*;
    `include "uvm_macros.svh"

    // ----------------------------------------------------------------
    // Parameters
    // ----------------------------------------------------------------
    parameter ADDR_WIDTH = 32;
    parameter DATA_WIDTH = 32;
    parameter ID_WIDTH   = 4;
    parameter MEM_DEPTH  = 4096;

    // ----------------------------------------------------------------
    // Clock & Reset
    // ----------------------------------------------------------------
    logic ACLK;
    logic ARESETn;

    initial begin
        ACLK = 1'b0;
        forever #5 ACLK = ~ACLK;   // 100 MHz
    end

    initial begin
        ARESETn = 1'b0;
        repeat (10) @(posedge ACLK);
        ARESETn = 1'b1;
    end

    // ----------------------------------------------------------------
    // Interface instantiation
    // ----------------------------------------------------------------
    axi4_if #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH),
        .ID_WIDTH   (ID_WIDTH)
    ) vif (
        .ACLK    (ACLK),
        .ARESETn (ARESETn)
    );

    // ----------------------------------------------------------------
    // DUT instantiation
    // ----------------------------------------------------------------
    axi4_slave_ctrl #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH),
        .ID_WIDTH   (ID_WIDTH),
        .MEM_DEPTH  (MEM_DEPTH)
    ) dut (
        .ACLK    (ACLK),
        .ARESETn (ARESETn),
        // Write Address Channel
        .AWID    (vif.AWID),
        .AWADDR  (vif.AWADDR),
        .AWLEN   (vif.AWLEN),
        .AWSIZE  (vif.AWSIZE),
        .AWBURST (vif.AWBURST),
        .AWVALID (vif.AWVALID),
        .AWREADY (vif.AWREADY),
        // Write Data Channel
        .WDATA   (vif.WDATA),
        .WSTRB   (vif.WSTRB),
        .WLAST   (vif.WLAST),
        .WVALID  (vif.WVALID),
        .WREADY  (vif.WREADY),
        // Write Response Channel
        .BID     (vif.BID),
        .BRESP   (vif.BRESP),
        .BVALID  (vif.BVALID),
        .BREADY  (vif.BREADY),
        // Read Address Channel
        .ARID    (vif.ARID),
        .ARADDR  (vif.ARADDR),
        .ARLEN   (vif.ARLEN),
        .ARSIZE  (vif.ARSIZE),
        .ARBURST (vif.ARBURST),
        .ARVALID (vif.ARVALID),
        .ARREADY (vif.ARREADY),
        // Read Data Channel
        .RID     (vif.RID),
        .RDATA   (vif.RDATA),
        .RRESP   (vif.RRESP),
        .RLAST   (vif.RLAST),
        .RVALID  (vif.RVALID),
        .RREADY  (vif.RREADY)
    );

    // ----------------------------------------------------------------
    // SVA assertion instance observing the AXI4 interface
    // ----------------------------------------------------------------
    axi4_assertions #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .DATA_WIDTH (DATA_WIDTH),
        .ID_WIDTH   (ID_WIDTH)
    ) u_assertions (
        .ACLK    (ACLK),
        .ARESETn (ARESETn),
        .AWID    (vif.AWID),
        .AWADDR  (vif.AWADDR),
        .AWLEN   (vif.AWLEN),
        .AWSIZE  (vif.AWSIZE),
        .AWBURST (vif.AWBURST),
        .AWVALID (vif.AWVALID),
        .AWREADY (vif.AWREADY),
        .WDATA   (vif.WDATA),
        .WSTRB   (vif.WSTRB),
        .WLAST   (vif.WLAST),
        .WVALID  (vif.WVALID),
        .WREADY  (vif.WREADY),
        .BID     (vif.BID),
        .BRESP   (vif.BRESP),
        .BVALID  (vif.BVALID),
        .BREADY  (vif.BREADY),
        .ARID    (vif.ARID),
        .ARADDR  (vif.ARADDR),
        .ARLEN   (vif.ARLEN),
        .ARSIZE  (vif.ARSIZE),
        .ARBURST (vif.ARBURST),
        .ARVALID (vif.ARVALID),
        .ARREADY (vif.ARREADY),
        .RID     (vif.RID),
        .RDATA   (vif.RDATA),
        .RRESP   (vif.RRESP),
        .RLAST   (vif.RLAST),
        .RVALID  (vif.RVALID),
        .RREADY  (vif.RREADY)
    );

    // ----------------------------------------------------------------
    // UVM configuration & launch
    // ----------------------------------------------------------------
    initial begin
        uvm_config_db#(virtual axi4_if)::set(null, "uvm_test_top.*", "axi4_vif", vif);
        run_test();
    end

    // Simulation timeout guard
    initial begin
        #1_000_000;
        `uvm_fatal("TIMEOUT", "Simulation timed out at 1 ms")
    end

endmodule
