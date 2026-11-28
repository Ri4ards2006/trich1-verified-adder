`default_nettype none
// A3: 16-bit comparisons a==b, a<b, a>=b
module top_a3 (input wire clk, output wire uart_tx, output wire [5:0] led);
    alu_hunt_top #(.TAG("A3"), .OUT_W(3)) u (.clk(clk), .uart_tx(uart_tx), .led(led));
endmodule

module dut_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output wire [2:0]  y
);
    wire [15:0] a16 = a[15:0];
    wire [15:0] b16 = b[15:0];
    assign y = { (a16 == b16), (a16 < b16), (a16 >= b16) };
endmodule

module ref_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output wire [2:0]  y
);
    function [2:0] cmp16_g(input [15:0] x, input [15:0] z);
        integer i; reg eq, lt, brw;
        begin
            eq = 1'b1;
            brw = 1'b0;
            for (i = 0; i < 16; i = i + 1) begin
                eq = eq & ~(x[i] ^ z[i]);
                brw = (~x[i] & z[i]) | (brw & ~(x[i] ^ z[i]));
            end
            lt = brw;
            cmp16_g = { eq, lt, ~lt };
        end
    endfunction
    assign y = cmp16_g(a[15:0], b[15:0]);
endmodule
