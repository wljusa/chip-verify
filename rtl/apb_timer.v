// APB countdown timer with optional interrupt on zero.
`timescale 1ns/1ps

module apb_timer (
    input  wire        pclk,
    input  wire        presetn,
    input  wire        psel,
    input  wire        penable,
    input  wire        pwrite,
    input  wire [7:0]  paddr,
    input  wire [31:0] pwdata,
    output reg  [31:0] prdata,
    output wire        pready,
    output wire        pslverr,
    output wire        irq
);
    localparam ADDR_CTRL  = 8'h00;
    localparam ADDR_LOAD  = 8'h04;
    localparam ADDR_COUNT = 8'h08;
    localparam ADDR_IRQ   = 8'h0C;

    reg        enable;
    reg        irq_en;
    reg [31:0] load;
    reg [31:0] count;
    reg        irq_stat;

    wire apb_setup  = psel && !penable;
    wire apb_access = psel && penable;
    wire addr_ok    = (paddr == ADDR_CTRL) || (paddr == ADDR_LOAD) ||
                      (paddr == ADDR_COUNT) || (paddr == ADDR_IRQ);

    assign pready  = 1'b1;
    assign pslverr = apb_access && !addr_ok;
`ifdef BUG_TIMER_MISS_IRQ
    assign irq = 1'b0;
`else
    assign irq = irq_stat && irq_en;
`endif

    always @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            enable   <= 1'b0;
            irq_en   <= 1'b0;
            load     <= 32'h0;
            count    <= 32'h0;
            irq_stat <= 1'b0;
            prdata   <= 32'h0;
        end else begin
            if (enable) begin
                if (count == 32'h0) begin
                    irq_stat <= 1'b1;
                    enable   <= 1'b0;
                end else begin
                    count <= count - 32'h1;
                    if (count == 32'h1) begin
                        irq_stat <= 1'b1;
                        enable   <= 1'b0;
                    end
                end
            end

            if (apb_access) begin
                if (pwrite && addr_ok) begin
                    case (paddr)
                        ADDR_CTRL: begin
                            enable <= pwdata[0];
                            irq_en <= pwdata[1];
                        end
                        ADDR_LOAD: begin
                            load  <= pwdata;
                            count <= pwdata;
                        end
                        ADDR_IRQ: begin
                            if (pwdata[0])
                                irq_stat <= 1'b0;
                        end
                        default: ;
                    endcase
                end
            end

            if (apb_setup && !pwrite) begin
                case (paddr)
                    ADDR_CTRL:  prdata <= {30'h0, irq_en, enable};
                    ADDR_LOAD:  prdata <= load;
                    ADDR_COUNT: prdata <= count;
                    ADDR_IRQ:   prdata <= {31'h0, irq_stat};
                    default:    prdata <= 32'h0;
                endcase
            end
        end
    end
endmodule
