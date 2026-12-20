module ddr_sva (
    input logic       clk,
    input logic       rst_n,
    input logic       cmd_valid,
    input logic [2:0] cmd,
    input logic [1:0] cmd_bank
);
  localparam CMD_ACT   = 3'd1;
  localparam CMD_READ  = 3'd2;
  localparam CMD_WRITE = 3'd3;
  localparam CMD_PRE   = 3'd4;

  logic [3:0] since_act [0:3];
  logic [3:0] since_pre [0:3];
  logic       bank_act  [0:3];
  integer i;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (i = 0; i < 4; i = i + 1) begin
        since_act[i] <= 4'hF;
        since_pre[i] <= 4'hF;
        bank_act[i]  <= 1'b0;
      end
    end else begin
      for (i = 0; i < 4; i = i + 1) begin
        if (since_act[i] != 4'hF) since_act[i] <= since_act[i] + 4'h1;
        if (since_pre[i] != 4'hF) since_pre[i] <= since_pre[i] + 4'h1;
      end
      if (cmd_valid && cmd == CMD_ACT) begin
        since_act[cmd_bank] <= 4'h0;
        bank_act[cmd_bank]  <= 1'b1;
      end
      if (cmd_valid && cmd == CMD_PRE) begin
        since_pre[cmd_bank] <= 4'h0;
        bank_act[cmd_bank]  <= 1'b0;
      end
    end
  end

  property p_trcd;
    @(posedge clk) disable iff (!rst_n)
      (cmd_valid && (cmd == CMD_READ || cmd == CMD_WRITE)) |-> (since_act[cmd_bank] >= 4'd3);
  endproperty
  assert property (p_trcd)
    else $error("DDR: READ/WRITE issued before tRCD");

  property p_trp;
    @(posedge clk) disable iff (!rst_n)
      (cmd_valid && cmd == CMD_ACT) |-> (since_pre[cmd_bank] >= 4'd3);
  endproperty
  assert property (p_trp)
    else $error("DDR: ACT issued before tRP");

  property p_tras;
    @(posedge clk) disable iff (!rst_n)
      (cmd_valid && cmd == CMD_PRE) |-> (since_act[cmd_bank] >= 4'd6);
  endproperty
  assert property (p_tras)
    else $error("DDR: PRE issued before tRAS");
endmodule
