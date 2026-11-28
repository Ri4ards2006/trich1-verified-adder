`default_nettype none
// A5: Addition & subtraction with constant 19683 (a + 32'd19683, a - 32'd19683)
module top_a5 (input wire clk, output wire uart_tx, output wire [5:0] led);
    alu_hunt_top #(.TAG("A5"), .OUT_W(66)) u (.clk(clk), .uart_tx(uart_tx), .led(led));
endmodule

module dut_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output wire [65:0] y
);
    wire [32:0] y_add = {1'b0, a} + 33'd19683;
    wire [32:0] y_sub = {1'b0, a} - 33'd19683;
    assign y = {y_add, y_sub};
endmodule

module ref_mod (
    input  wire        clk, srst, en,
    input  wire [31:0] a, b,
    output wire [65:0] y
);
    localparam [31:0] K = 32'd19683;
    function [32:0] addk_g(input [31:0] x);
        integer i; reg c;
        begin
            c = 1'b0;
            for (i = 0; i < 32; i = i + 1) begin
                addk_g[i] = x[i] ^ K[i] ^ c;
                c = (x[i] & K[i]) | (c & (x[i] ^ K[i]));
            end
            addk_g[32] = c;
        end
    endfunction
    function [32:0] subk_g(input [31:0] x);
        integer i; reg brw;
        begin
            brw = 1'b0;
            for (i = 0; i < 32; i = i + 1) begin
                subk_g[i] = x[i] ^ K[i] ^ brw;
                brw = (~x[i] & K[i]) | (brw & ~(x[i] ^ K[i]));
            end
            subk_g[32] = brw;
        end
    endfunction
    assign y = {addk_g(a), subk_g(a)};
endmodule
