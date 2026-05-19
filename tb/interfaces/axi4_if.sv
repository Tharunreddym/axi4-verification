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
