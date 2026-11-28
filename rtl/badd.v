// badd.v -- W-bit binary baseline (two's complement), same interface shape
`default_nettype none
module badd #(
    parameter integer W = 15
) (
    input  wire [W-1:0] a,
    input  wire [W-1:0] b,
    input  wire         ci,
    output wire [W-1:0] s,
    output wire         co
);
    assign {co, s} = a + b + {{(W-1){1'b0}}, ci};
endmodule

module bsub #(
    parameter integer W = 15
) (
    input  wire [W-1:0] a,
    input  wire [W-1:0] b,
    output wire [W-1:0] s
);
    assign s = a - b;
endmodule
`default_nettype wire
