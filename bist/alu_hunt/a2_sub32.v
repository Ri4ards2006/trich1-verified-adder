`default_nettype none
// A2: 32-bit subtraction a - b
module top_a2 (input wire clk, output wire uart_tx, output wire [5:0] led);
    alu_hunt_top #(.TAG("A2"), .OUT_W(33)) u (.clk(clk), .uart_tx(uart_tx), .led(led));
endmodule

module dut_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output wire [32:0] y
);
    assign y = {1'b0, a} - {1'b0, b};
endmodule

module ref_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output wire [32:0] y
);
    function [32:0] sub32_g(input [31:0] x, input [31:0] z);
        integer i; reg brw;
        begin
            brw = 1'b0;
            for (i = 0; i < 32; i = i + 1) begin
                sub32_g[i] = x[i] ^ z[i] ^ brw;
                brw = (~x[i] & z[i]) | (brw & ~(x[i] ^ z[i]));
            end
            sub32_g[32] = brw;
        end
    endfunction
    assign y = sub32_g(a, b);
endmodule
