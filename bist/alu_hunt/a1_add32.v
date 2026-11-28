`default_nettype none
// A1: 32-bit addition a + b
module top_a1 (input wire clk, output wire uart_tx, output wire [5:0] led);
    alu_hunt_top #(.TAG("A1"), .OUT_W(33)) u (.clk(clk), .uart_tx(uart_tx), .led(led));
endmodule

module dut_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output wire [32:0] y
);
    assign y = {1'b0, a} + {1'b0, b};
endmodule

module ref_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output wire [32:0] y
);
    function [32:0] add32_g(input [31:0] x, input [31:0] z);
        integer i; reg c;
        begin
            c = 1'b0;
            for (i = 0; i < 32; i = i + 1) begin
                add32_g[i] = x[i] ^ z[i] ^ c;
                c = (x[i] & z[i]) | (c & (x[i] ^ z[i]));
            end
            add32_g[32] = c;
        end
    endfunction
    assign y = add32_g(a, b);
endmodule
