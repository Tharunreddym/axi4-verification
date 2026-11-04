// Always-on controller for independent AXI read/write path clock gating.
// The path remains awake until the corresponding FSM reports that the entire
// transaction has drained, including response backpressure.

module axi4_icg (
  input  logic clk,
  input  logic enable,
  input  logic test_enable,
  output logic gclk
);
  logic enable_latched;
  always_latch begin
    if (!clk)
      enable_latched <= enable || test_enable;
  end
  assign gclk = clk && enable_latched;
endmodule

module axi4_path_power_ctrl #(
  parameter integer IDLE_CYCLES = 8,
  parameter integer WAKEUP_CYCLES = 2,
  parameter integer COUNTER_WIDTH = (IDLE_CYCLES > WAKEUP_CYCLES) ?
                                    $clog2(IDLE_CYCLES + 1) : $clog2(WAKEUP_CYCLES + 1)
) (
  input  logic clk,
  input  logic rst_n,
  input  logic read_busy,
  input  logic arvalid,
  input  logic write_busy,
  input  logic awvalid,
  input  logic wvalid,
  output logic rd_clk_enable,
  output logic wr_clk_enable,
  output logic rd_path_awake,
  output logic wr_path_awake,
  output logic rd_path_sleep,
  output logic wr_path_sleep
);
  localparam logic [1:0] PATH_ACTIVE = 2'd0;
  localparam logic [1:0] PATH_SLEEP  = 2'd1;
  localparam logic [1:0] PATH_WAKE   = 2'd2;

  logic [1:0] rd_state_q, wr_state_q;
  logic [COUNTER_WIDTH-1:0] rd_idle_q, wr_idle_q;
  logic [COUNTER_WIDTH-1:0] rd_wake_q, wr_wake_q;

  assign rd_path_awake = (rd_state_q == PATH_ACTIVE);
  assign wr_path_awake = (wr_state_q == PATH_ACTIVE);
  assign rd_path_sleep = (rd_state_q == PATH_SLEEP);
  assign wr_path_sleep = (wr_state_q == PATH_SLEEP);

  // Wake is an always-on decision. During SLEEP, ARVALID/AWVALID are held
  // by the AXI master because READY remains low until the wake interval ends.
  assign rd_clk_enable = (rd_state_q == PATH_WAKE) ||
                         ((rd_state_q == PATH_ACTIVE) && (read_busy || arvalid));
  assign wr_clk_enable = (wr_state_q == PATH_WAKE) ||
                         ((wr_state_q == PATH_ACTIVE) && (write_busy || awvalid || wvalid));

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rd_state_q <= PATH_ACTIVE;
      wr_state_q <= PATH_ACTIVE;
      rd_idle_q  <= '0;
      wr_idle_q  <= '0;
      rd_wake_q  <= '0;
      wr_wake_q  <= '0;
    end else begin
      case (rd_state_q)
        PATH_ACTIVE: begin
          if (read_busy || arvalid) begin
            rd_idle_q <= '0;
          end else if (IDLE_CYCLES <= 1 || rd_idle_q >= IDLE_CYCLES - 1) begin
            rd_state_q <= PATH_SLEEP;
            rd_idle_q  <= '0;
          end else begin
            rd_idle_q <= rd_idle_q + 1'b1;
          end
        end
        PATH_SLEEP: begin
          if (arvalid) begin
            rd_state_q <= PATH_WAKE;
            rd_wake_q  <= '0;
          end
        end
        PATH_WAKE: begin
          if (WAKEUP_CYCLES <= 1 || rd_wake_q >= WAKEUP_CYCLES - 1) begin
            rd_state_q <= PATH_ACTIVE;
            rd_wake_q  <= '0;
            rd_idle_q  <= '0;
          end else begin
            rd_wake_q <= rd_wake_q + 1'b1;
          end
        end
        default: begin
          rd_state_q <= PATH_ACTIVE;
          rd_idle_q  <= '0;
          rd_wake_q  <= '0;
        end
      endcase

      case (wr_state_q)
        PATH_ACTIVE: begin
          if (write_busy || awvalid || wvalid) begin
            wr_idle_q <= '0;
          end else if (IDLE_CYCLES <= 1 || wr_idle_q >= IDLE_CYCLES - 1) begin
            wr_state_q <= PATH_SLEEP;
            wr_idle_q  <= '0;
          end else begin
            wr_idle_q <= wr_idle_q + 1'b1;
          end
        end
        PATH_SLEEP: begin
          if (awvalid || wvalid) begin
            wr_state_q <= PATH_WAKE;
            wr_wake_q  <= '0;
          end
        end
        PATH_WAKE: begin
          if (WAKEUP_CYCLES <= 1 || wr_wake_q >= WAKEUP_CYCLES - 1) begin
            wr_state_q <= PATH_ACTIVE;
            wr_wake_q  <= '0;
            wr_idle_q  <= '0;
          end else begin
            wr_wake_q <= wr_wake_q + 1'b1;
          end
        end
        default: begin
          wr_state_q <= PATH_ACTIVE;
          wr_idle_q  <= '0;
          wr_wake_q  <= '0;
        end
      endcase
    end
  end
endmodule

module axi4_slave_ctrl_lp #(
  parameter integer ADDR_WIDTH = 32,
  parameter integer DATA_WIDTH = 32,
  parameter integer ID_WIDTH = 4,
  parameter integer MEM_DEPTH = 4096,
  parameter integer IDLE_CYCLES = 8,
  parameter integer WAKEUP_CYCLES = 2
) (
  input  logic ACLK,
  input  logic ARESETn,
  input  logic [ID_WIDTH-1:0] AWID,
  input  logic [ADDR_WIDTH-1:0] AWADDR,
  input  logic [7:0] AWLEN,
  input  logic [2:0] AWSIZE,
  input  logic [1:0] AWBURST,
  input  logic AWVALID,
  output logic AWREADY,
  input  logic [DATA_WIDTH-1:0] WDATA,
  input  logic [DATA_WIDTH/8-1:0] WSTRB,
  input  logic WLAST,
  input  logic WVALID,
  output logic WREADY,
  output logic [ID_WIDTH-1:0] BID,
  output logic [1:0] BRESP,
  output logic BVALID,
  input  logic BREADY,
  input  logic [ID_WIDTH-1:0] ARID,
  input  logic [ADDR_WIDTH-1:0] ARADDR,
  input  logic [7:0] ARLEN,
  input  logic [2:0] ARSIZE,
  input  logic [1:0] ARBURST,
  input  logic ARVALID,
  output logic ARREADY,
  output logic [ID_WIDTH-1:0] RID,
  output logic [DATA_WIDTH-1:0] RDATA,
  output logic [1:0] RRESP,
  output logic RLAST,
  output logic RVALID,
  input  logic RREADY,
  output logic read_path_sleep,
  output logic write_path_sleep,
  output logic rd_clk_dbg,
  output logic wr_clk_dbg
);
  localparam integer STRB_WIDTH = DATA_WIDTH / 8;
  localparam integer ADDR_LSB = $clog2(STRB_WIDTH);
  localparam integer MEM_ADDR_BITS = $clog2(MEM_DEPTH);

  localparam logic [1:0] W_IDLE = 2'd0, W_DATA = 2'd1, W_RESP = 2'd2;
  localparam logic [1:0] R_IDLE = 2'd0, R_DATA = 2'd1;

  logic [7:0] mem [0:MEM_DEPTH-1];
  logic [1:0] wr_state_q, rd_state_q;
  logic [ADDR_WIDTH-1:0] wr_addr_q, rd_addr_q;
  logic [7:0] wr_len_q, rd_len_q;
  logic [2:0] wr_size_q, rd_size_q;
  logic [1:0] wr_burst_q, rd_burst_q;
  logic [ID_WIDTH-1:0] wr_id_q, rd_id_q;
  logic [7:0] wr_beat_q, rd_beat_q;
  logic rd_clk_enable, wr_clk_enable;
  logic rd_path_awake, wr_path_awake;
  logic read_busy, write_busy;
  integer init_i;

  assign read_busy = (rd_state_q != R_IDLE);
  assign write_busy = (wr_state_q != W_IDLE);

  axi4_path_power_ctrl #(
    .IDLE_CYCLES(IDLE_CYCLES),
    .WAKEUP_CYCLES(WAKEUP_CYCLES)
  ) u_path_pm (
    .clk(ACLK), .rst_n(ARESETn),
    .read_busy(read_busy), .arvalid(ARVALID),
    .write_busy(write_busy), .awvalid(AWVALID), .wvalid(WVALID),
    .rd_clk_enable(rd_clk_enable), .wr_clk_enable(wr_clk_enable),
    .rd_path_awake(rd_path_awake), .wr_path_awake(wr_path_awake),
    .rd_path_sleep(read_path_sleep), .wr_path_sleep(write_path_sleep)
  );

  axi4_icg u_rd_icg (
    .clk(ACLK), .enable(rd_clk_enable), .test_enable(1'b0), .gclk(rd_clk_dbg)
  );
  axi4_icg u_wr_icg (
    .clk(ACLK), .enable(wr_clk_enable), .test_enable(1'b0), .gclk(wr_clk_dbg)
  );

  function automatic logic [ADDR_WIDTH-1:0] calc_next_addr(
    input logic [ADDR_WIDTH-1:0] cur_addr,
    input logic [2:0] size,
    input logic [1:0] burst
  );
    case (burst)
      2'b00: return cur_addr;
      2'b01: return cur_addr + (1 << size);
      default: return cur_addr + (1 << size);
    endcase
  endfunction

  assign AWREADY = (wr_state_q == W_IDLE) && wr_path_awake;
  assign WREADY  = (wr_state_q == W_DATA) && wr_path_awake;
  assign BVALID  = (wr_state_q == W_RESP) && wr_path_awake;
  assign BID     = wr_id_q;
  assign BRESP   = 2'b00;

  always_ff @(posedge wr_clk_dbg or negedge ARESETn) begin
    if (!ARESETn) begin
      wr_state_q <= W_IDLE;
      wr_addr_q <= '0;
      wr_len_q <= '0;
      wr_size_q <= '0;
      wr_burst_q <= '0;
      wr_id_q <= '0;
      wr_beat_q <= '0;
    end else begin
      case (wr_state_q)
        W_IDLE: begin
          if (AWVALID && AWREADY) begin
            wr_addr_q <= AWADDR;
            wr_len_q <= AWLEN;
            wr_size_q <= AWSIZE;
            wr_burst_q <= AWBURST;
            wr_id_q <= AWID;
            wr_beat_q <= '0;
            wr_state_q <= W_DATA;
          end
        end
        W_DATA: begin
          if (WVALID && WREADY) begin
            for (int lane = 0; lane < STRB_WIDTH; lane = lane + 1) begin
              if (WSTRB[lane])
                mem[{wr_addr_q[MEM_ADDR_BITS-1:ADDR_LSB], {ADDR_LSB{1'b0}}} + lane]
                  <= WDATA[lane*8 +: 8];
            end
            wr_addr_q <= calc_next_addr(wr_addr_q, wr_size_q, wr_burst_q);
            wr_beat_q <= wr_beat_q + 1'b1;
            if (WLAST)
              wr_state_q <= W_RESP;
          end
        end
        W_RESP: begin
          if (BVALID && BREADY)
            wr_state_q <= W_IDLE;
        end
        default: wr_state_q <= W_IDLE;
      endcase
    end
  end

  assign ARREADY = (rd_state_q == R_IDLE) && rd_path_awake;
  assign RVALID = (rd_state_q == R_DATA) && rd_path_awake;
  assign RID = rd_id_q;
  assign RRESP = 2'b00;
  assign RLAST = (rd_state_q == R_DATA) && (rd_beat_q == rd_len_q);

  always_comb begin
    RDATA = '0;
    for (integer lane = 0; lane < STRB_WIDTH; lane = lane + 1) begin
      RDATA[lane*8 +: 8] =
        mem[{rd_addr_q[MEM_ADDR_BITS-1:ADDR_LSB], {ADDR_LSB{1'b0}}} + lane];
    end
  end

  always_ff @(posedge rd_clk_dbg or negedge ARESETn) begin
    if (!ARESETn) begin
      rd_state_q <= R_IDLE;
      rd_addr_q <= '0;
      rd_len_q <= '0;
      rd_size_q <= '0;
      rd_burst_q <= '0;
      rd_id_q <= '0;
      rd_beat_q <= '0;
    end else begin
      case (rd_state_q)
        R_IDLE: begin
          if (ARVALID && ARREADY) begin
            rd_addr_q <= ARADDR;
            rd_len_q <= ARLEN;
            rd_size_q <= ARSIZE;
            rd_burst_q <= ARBURST;
            rd_id_q <= ARID;
            rd_beat_q <= '0;
            rd_state_q <= R_DATA;
          end
        end
        R_DATA: begin
          if (RVALID && RREADY) begin
            rd_addr_q <= calc_next_addr(rd_addr_q, rd_size_q, rd_burst_q);
            rd_beat_q <= rd_beat_q + 1'b1;
            if (rd_beat_q == rd_len_q)
              rd_state_q <= R_IDLE;
          end
        end
        default: rd_state_q <= R_IDLE;
      endcase
    end
  end

  initial begin
    for (init_i = 0; init_i < MEM_DEPTH; init_i = init_i + 1)
      mem[init_i] = 8'h00;
  end
endmodule
