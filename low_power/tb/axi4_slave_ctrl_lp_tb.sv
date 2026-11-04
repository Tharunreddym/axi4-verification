module axi4_slave_ctrl_lp_tb;
  logic ACLK = 1'b0;
  logic ARESETn;
  logic [3:0] AWID, BID, ARID, RID;
  logic [31:0] AWADDR, ARADDR, WDATA, RDATA;
  logic [7:0] AWLEN, ARLEN;
  logic [2:0] AWSIZE, ARSIZE;
  logic [1:0] AWBURST, ARBURST, BRESP, RRESP;
  logic AWVALID, AWREADY, WLAST, WVALID, WREADY, BVALID, BREADY;
  logic ARVALID, ARREADY, RLAST, RVALID, RREADY;
  logic [3:0] WSTRB;
  logic read_path_sleep, write_path_sleep, rd_clk_dbg, wr_clk_dbg;
  integer rd_edges, wr_edges;

  always #5 ACLK = ~ACLK;
  always @(posedge rd_clk_dbg) rd_edges = rd_edges + 1;
  always @(posedge wr_clk_dbg) wr_edges = wr_edges + 1;

  axi4_slave_ctrl_lp #(.IDLE_CYCLES(4), .WAKEUP_CYCLES(2)) dut (.*);

  task automatic send_write;
    begin
      @(negedge ACLK);
      AWID=4'h3; AWADDR=32'h0000_0100; AWLEN=0; AWSIZE=3'd2; AWBURST=2'b01; AWVALID=1;
      wait (AWREADY === 1'b1);
      @(posedge ACLK);
      #1;
      @(negedge ACLK);
      AWVALID=0; WDATA=32'hA1B2_C3D4; WSTRB=4'b1111; WLAST=1; WVALID=1;
      wait (WREADY === 1'b1);
      @(posedge ACLK);
      #1;
      @(negedge ACLK);
      WVALID=0; WLAST=0; BREADY=1;
      wait (BVALID === 1'b1);
      @(posedge ACLK);
      #1;
      @(negedge ACLK);
      BREADY=0;
    end
  endtask

  task automatic send_read(input logic [31:0] expected);
    begin
      @(negedge ACLK);
      ARID=4'h5; ARADDR=32'h0000_0100; ARLEN=0; ARSIZE=3'd2; ARBURST=2'b01; ARVALID=1;
      wait (ARREADY === 1'b1);
      @(posedge ACLK);
      #1;
      @(negedge ACLK);
      ARVALID=0;
      if (!RVALID || RDATA !== expected)
        $fatal(1, "AXI low-power read mismatch: valid=%b data=%08h expected=%08h", RVALID, RDATA, expected);
      RREADY=1;
      @(posedge ACLK);
      #1;
      @(negedge ACLK);
      RREADY=0;
    end
  endtask

  initial begin
    rd_edges=0; wr_edges=0;
    ARESETn=0;
    AWID=0; AWADDR=0; AWLEN=0; AWSIZE=0; AWBURST=0; AWVALID=0;
    WDATA=0; WSTRB=0; WLAST=0; WVALID=0; BREADY=0;
    ARID=0; ARADDR=0; ARLEN=0; ARSIZE=0; ARBURST=0; ARVALID=0; RREADY=0;

    repeat (3) @(posedge ACLK);
    @(negedge ACLK);
    ARESETn=1;
    wait (read_path_sleep && write_path_sleep);

    // Wake and exercise only the write path; the read path stays asleep.
    send_write();
    if (!read_path_sleep)
      $fatal(1, "Write traffic must not wake the independent read path");
    wait (write_path_sleep);

    // Read path wakes independently and checks the data written above.
    send_read(32'hA1B2_C3D4);
    if (!write_path_sleep)
      $fatal(1, "Read traffic must not wake the independent write path");

    // Hold RREADY low: the read path must remain clocked and awake while RVALID is stalled.
    @(negedge ACLK);
    ARID=4'h6; ARADDR=32'h0000_0100; ARLEN=0; ARSIZE=3'd2; ARBURST=2'b01; ARVALID=1;
    wait (ARREADY === 1'b1);
    @(posedge ACLK);
    #1;
    @(negedge ACLK);
    ARVALID=0;
    repeat (6) @(posedge ACLK);
    #1;
    if (!RVALID || read_path_sleep || !rd_clk_dbg)
      $fatal(1, "Read path slept or stopped clocking with a stalled response");
    @(negedge ACLK);
    RREADY=1;
    @(posedge ACLK);
    #1;
    @(negedge ACLK);
    RREADY=0;

    wait (read_path_sleep && write_path_sleep);
    $display("PASS: independent AXI path wake-up, transaction drain, and response backpressure.");
    $finish;
  end

  initial begin
    #20000;
    $fatal(1, "Timeout in axi4_slave_ctrl_lp_tb");
  end
endmodule
