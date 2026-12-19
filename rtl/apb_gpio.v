// APB GPIO: 8-bit direction, output, input sample, change interrupt.
`timescale 1ns/1ps

module apb_gpio (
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
    input  wire [7:0]  gpio_in,
    output wire [7:0]  gpio_out,
    output wire [7:0]  gpio_oe,
    output wire        irq
);
    localparam ADDR_DATA_OUT = 8'h00;
    localparam ADDR_DATA_IN  = 8'h04;
    localparam ADDR_DIR      = 8'h08;
    localparam ADDR_IRQ_EN   = 8'h0C;
    localparam ADDR_IRQ_STAT = 8'h10;

    reg [7:0] data_out;
    reg [7:0] dir;
    reg [7:0] irq_en;
    reg [7:0] irq_stat;
    reg [7:0] gpio_in_d;

    wire apb_setup  = psel && !penable;
    wire apb_access = psel && penable;
    wire addr_ok    = (paddr == ADDR_DATA_OUT) || (paddr == ADDR_DATA_IN) ||
                      (paddr == ADDR_DIR) || (paddr == ADDR_IRQ_EN) ||
                      (paddr == ADDR_IRQ_STAT);

    assign pready   = 1'b1;
    assign pslverr  = apb_access && !addr_ok;
    assign gpio_out = data_out;
    assign gpio_oe  = dir;
    assign irq      = |(irq_stat & irq_en);

    always @(posedge pclk or negedge presetn) begin
        if (!presetn) begin
            data_out  <= 8'h00;
            dir       <= 8'h00;
            irq_en    <= 8'h00;
            irq_stat  <= 8'h00;
            gpio_in_d <= 8'h00;
            prdata    <= 32'h0;
        end else begin
            gpio_in_d <= gpio_in;
            irq_stat  <= irq_stat | (gpio_in ^ gpio_in_d);

            if (apb_access) begin
                if (pwrite && addr_ok) begin
                    case (paddr)
                        ADDR_DATA_OUT: data_out <= pwdata[7:0];
                        ADDR_DIR:      dir      <= pwdata[7:0];
                        ADDR_IRQ_EN:   irq_en   <= pwdata[7:0];
                        ADDR_IRQ_STAT: irq_stat <= irq_stat & ~pwdata[7:0];
                        default: ;
                    endcase
                end
            end

            if (apb_setup && !pwrite) begin
                case (paddr)
                    ADDR_DATA_OUT: prdata <= {24'h0, data_out};
                    ADDR_DATA_IN:  prdata <= {24'h0, gpio_in};
                    ADDR_DIR:      prdata <= {24'h0, dir};
                    ADDR_IRQ_EN:   prdata <= {24'h0, irq_en};
                    ADDR_IRQ_STAT: prdata <= {24'h0, irq_stat};
                    default:       prdata <= 32'h0;
                endcase
`ifdef BUG_GPIO_RDATA_SHIFT
                case (paddr)
                    ADDR_DATA_OUT: prdata <= {23'h0, data_out, 1'b0};
                    ADDR_DATA_IN:  prdata <= {23'h0, gpio_in, 1'b0};
                    ADDR_DIR:      prdata <= {23'h0, dir, 1'b0};
                    ADDR_IRQ_EN:   prdata <= {23'h0, irq_en, 1'b0};
                    ADDR_IRQ_STAT: prdata <= {23'h0, irq_stat, 1'b0};
                    default:       prdata <= 32'h0;
                endcase
`endif
            end
        end
    end
endmodule
