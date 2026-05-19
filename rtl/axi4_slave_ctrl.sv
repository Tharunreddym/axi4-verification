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

    // ----------------------------------------------------------------
    // Memory initialisation (optional – zero fill)
    // ----------------------------------------------------------------
    initial begin
        foreach (mem[i]) mem[i] = 8'h00;
    end

endmodule
