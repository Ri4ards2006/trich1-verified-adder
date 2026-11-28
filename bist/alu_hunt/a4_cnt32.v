`default_nettype none
// A4: 32-bit counter +1 with enable and synchronous reset
module top_a4 (input wire clk, output wire uart_tx, output wire [5:0] led);
    alu_hunt_top #(.TAG("A4"), .OUT_W(32)) u (.clk(clk), .uart_tx(uart_tx), .led(led));
endmodule

module dut_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output reg  [31:0] y = 32'd0
);
    always @(posedge clk) begin
        if (srst)    y <= 32'd0;
        else if (en) y <= y + 32'd1;
    end
endmodule

module ref_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output reg  [31:0] y = 32'd0
);
    function [31:0] inc32_g(input [31:0] x);
        integer i; reg c;
        begin
            c = 1'b1;
            for (i = 0; i < 32; i = i + 1) begin
                inc32_g[i] = x[i] ^ c;
                c = x[i] & c;
            end
        end
    endfunction
    always @(posedge clk) begin
        if (srst)    y <= 32'd0;
        else if (en) y <= inc32_g(y);
    end
endmodule
