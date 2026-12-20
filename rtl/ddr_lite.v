// Simplified DDR controller: AXI4-Lite regs/window, ACT/READ/WRITE/PRE timing.
`timescale 1ns/1ps

module ddr_lite (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] s_axi_awaddr,
    input  wire        s_axi_awvalid,
    output reg         s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output reg         s_axi_wready,
    output reg  [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [31:0] s_axi_araddr,
    input  wire        s_axi_arvalid,
    output reg         s_axi_arready,
    output reg  [31:0] s_axi_rdata,
    output reg  [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,
    output reg         cmd_valid,
    output reg  [2:0]  cmd,
    output reg  [1:0]  cmd_bank,
    output reg  [3:0]  cmd_row,
    output reg  [3:0]  cmd_col
);
    localparam CMD_NOP   = 3'd0;
    localparam CMD_ACT   = 3'd1;
    localparam CMD_READ  = 3'd2;
    localparam CMD_WRITE = 3'd3;
    localparam CMD_PRE   = 3'd4;

    localparam T_RCD = 4'd3;
    localparam T_RP  = 4'd3;
    localparam T_RAS = 4'd6;

    localparam ST_IDLE  = 3'd0;
    localparam ST_PRE   = 3'd1;
    localparam ST_ACT   = 3'd2;
    localparam ST_RW    = 3'd3;
    localparam ST_BRESP = 3'd4;
    localparam ST_RRESP = 3'd5;

    localparam RESP_OKAY   = 2'b00;
    localparam RESP_SLVERR = 2'b10;

    reg [2:0]  state;
    reg [31:0] addr_q;
    reg [31:0] wdata_q;
    reg [3:0]  wstrb_q;
    reg        write_q;
    reg        aw_hs;
    reg        w_hs;
    reg [3:0]  wait_cnt;
    reg        bank_act [0:3];
    reg [3:0]  open_row [0:3];
    reg [31:0] mem [0:3][0:15][0:15];
    reg        busy;
    reg        pre_wait;

    wire [1:0] bank = addr_q[13:12];
    wire [3:0] row  = addr_q[11:8];
    wire [3:0] col  = addr_q[7:2];
    wire       win  = (addr_q[31:28] == 4'h8);
    wire       regn = (addr_q[31:12] == 20'h00003);

    integer i, b, r, c;

    function automatic mapped_addr;
        input [31:0] addr;
        begin
            mapped_addr = (addr[31:12] == 20'h00003) || (addr[31:28] == 4'h8);
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= ST_IDLE;
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;
            s_axi_bresp   <= RESP_OKAY;
            s_axi_bvalid  <= 1'b0;
            s_axi_arready <= 1'b0;
            s_axi_rdata   <= 32'h0;
            s_axi_rresp   <= RESP_OKAY;
            s_axi_rvalid  <= 1'b0;
            cmd_valid     <= 1'b0;
            cmd           <= CMD_NOP;
            cmd_bank      <= 2'h0;
            cmd_row       <= 4'h0;
            cmd_col       <= 4'h0;
            addr_q        <= 32'h0;
            wdata_q       <= 32'h0;
            wstrb_q       <= 4'h0;
            write_q       <= 1'b0;
            aw_hs         <= 1'b0;
            w_hs          <= 1'b0;
            wait_cnt      <= 4'h0;
            busy          <= 1'b0;
            pre_wait      <= 1'b0;
            for (i = 0; i < 4; i = i + 1) begin
                bank_act[i] <= 1'b0;
                open_row[i] <= 4'h0;
            end
            for (b = 0; b < 4; b = b + 1)
                for (r = 0; r < 16; r = r + 1)
                    for (c = 0; c < 16; c = c + 1)
                        mem[b][r][c] <= 32'h0;
        end else begin
            cmd_valid <= 1'b0;
            cmd       <= CMD_NOP;

            case (state)
                ST_IDLE: begin
                    s_axi_bvalid  <= 1'b0;
                    s_axi_rvalid  <= 1'b0;
                    busy          <= 1'b0;
                    s_axi_awready <= !aw_hs;
                    s_axi_wready  <= !w_hs;
                    s_axi_arready <= !(aw_hs || w_hs);
                    if (s_axi_awvalid && s_axi_awready) begin
                        aw_hs  <= 1'b1;
                        addr_q <= s_axi_awaddr;
                    end
                    if (s_axi_wvalid && s_axi_wready) begin
                        w_hs    <= 1'b1;
                        wdata_q <= s_axi_wdata;
                        wstrb_q <= s_axi_wstrb;
                    end
                    if ((aw_hs || (s_axi_awvalid && s_axi_awready)) &&
                        (w_hs  || (s_axi_wvalid  && s_axi_wready))) begin
                        if (!aw_hs)
                            addr_q <= s_axi_awaddr;
                        if (!w_hs) begin
                            wdata_q <= s_axi_wdata;
                            wstrb_q <= s_axi_wstrb;
                        end
                        s_axi_awready <= 1'b0;
                        s_axi_wready  <= 1'b0;
                        s_axi_arready <= 1'b0;
                        write_q       <= 1'b1;
                        aw_hs         <= 1'b0;
                        w_hs          <= 1'b0;
                        busy          <= 1'b1;
                        wait_cnt      <= 4'h0;
                        state         <= ST_PRE;
                    end else if (s_axi_arvalid && s_axi_arready && !aw_hs && !w_hs) begin
                        s_axi_awready <= 1'b0;
                        s_axi_wready  <= 1'b0;
                        s_axi_arready <= 1'b0;
                        addr_q        <= s_axi_araddr;
                        write_q       <= 1'b0;
                        busy          <= 1'b1;
                        wait_cnt      <= 4'h0;
                        state         <= ST_PRE;
                    end
                end
                ST_PRE: begin
                    if (!mapped_addr(addr_q)) begin
                        if (write_q) begin
                            s_axi_bresp  <= RESP_SLVERR;
                            s_axi_bvalid <= 1'b1;
                            state        <= ST_BRESP;
                        end else begin
                            s_axi_rdata  <= 32'h0;
                            s_axi_rresp  <= RESP_SLVERR;
                            s_axi_rvalid <= 1'b1;
                            state        <= ST_RRESP;
                        end
                    end else if (regn) begin
                        if (write_q) begin
                            s_axi_bresp  <= RESP_OKAY;
                            s_axi_bvalid <= 1'b1;
                            state        <= ST_BRESP;
                        end else begin
                            case (addr_q[7:0])
                                8'h00: s_axi_rdata <= {20'h0, T_RAS, T_RP, T_RCD};
                                8'h04: s_axi_rdata <= {31'h0, busy};
                                default: begin
                                    s_axi_rdata <= 32'h0;
                                    s_axi_rresp <= RESP_SLVERR;
                                end
                            endcase
                            if (addr_q[7:0] == 8'h00 || addr_q[7:0] == 8'h04)
                                s_axi_rresp <= RESP_OKAY;
                            s_axi_rvalid <= 1'b1;
                            state        <= ST_RRESP;
                        end
                    end else if (pre_wait) begin
                        if (wait_cnt < T_RP) begin
                            wait_cnt <= wait_cnt + 4'h1;
                        end else begin
                            pre_wait <= 1'b0;
                            wait_cnt <= 4'h0;
                            state    <= ST_ACT;
                        end
                    end else if (bank_act[bank] && open_row[bank] != row) begin
                        cmd_valid      <= 1'b1;
                        cmd            <= CMD_PRE;
                        cmd_bank       <= bank;
                        bank_act[bank] <= 1'b0;
                        pre_wait       <= 1'b1;
                        wait_cnt       <= 4'h0;
                    end else if (!bank_act[bank]) begin
                        wait_cnt <= 4'h0;
                        state    <= ST_ACT;
                    end else begin
                        wait_cnt <= 4'h0;
                        state    <= ST_RW;
                    end
                end
                ST_ACT: begin
                    if (wait_cnt == 4'h0) begin
                        cmd_valid      <= 1'b1;
                        cmd            <= CMD_ACT;
                        cmd_bank       <= bank;
                        cmd_row        <= row;
                        bank_act[bank] <= 1'b1;
                        open_row[bank] <= row;
                        wait_cnt       <= 4'h1;
                    end else if (
`ifdef BUG_DDR_TRCD
                        wait_cnt < 4'd1
`else
                        wait_cnt < T_RCD
`endif
                    ) begin
                        wait_cnt <= wait_cnt + 4'h1;
                    end else begin
                        wait_cnt <= 4'h0;
                        state    <= ST_RW;
                    end
                end
                ST_RW: begin
                    cmd_valid <= 1'b1;
                    cmd_bank  <= bank;
                    cmd_row   <= row;
                    cmd_col   <= col;
                    if (write_q) begin
                        cmd <= CMD_WRITE;
                        if (wstrb_q[0]) mem[bank][row][col][7:0]   <= wdata_q[7:0];
                        if (wstrb_q[1]) mem[bank][row][col][15:8]  <= wdata_q[15:8];
                        if (wstrb_q[2]) mem[bank][row][col][23:16] <= wdata_q[23:16];
                        if (wstrb_q[3]) mem[bank][row][col][31:24] <= wdata_q[31:24];
                        s_axi_bresp  <= RESP_OKAY;
                        s_axi_bvalid <= 1'b1;
                        state        <= ST_BRESP;
                    end else begin
                        cmd          <= CMD_READ;
                        s_axi_rdata  <= mem[bank][row][col];
                        s_axi_rresp  <= RESP_OKAY;
                        s_axi_rvalid <= 1'b1;
                        state        <= ST_RRESP;
                    end
                end
                ST_BRESP: begin
                    if (s_axi_bready) begin
                        s_axi_bvalid <= 1'b0;
                        busy         <= 1'b0;
                        state        <= ST_IDLE;
                    end
                end
                ST_RRESP: begin
                    if (s_axi_rready) begin
                        s_axi_rvalid <= 1'b0;
                        busy         <= 1'b0;
                        state        <= ST_IDLE;
                    end
                end
                default: state <= ST_IDLE;
            endcase
        end
    end
endmodule
