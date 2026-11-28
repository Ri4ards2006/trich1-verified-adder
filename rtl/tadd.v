// tadd.v -- N-trit balanced-ternary ripple-carry adder (2B1T), LSB = trit 0
`default_nettype none
module tadd #(
    parameter integer N = 9
) (
    input  wire [2*N-1:0] a,
    input  wire [2*N-1:0] b,
    input  wire [1:0]     ci,
    output wire [2*N-1:0] s,
    output wire [1:0]     co
`ifdef FORMAL
  , output wire [2*N+1:0] dbg_c          // witness carry vector for the compositional proof
`endif
);
    wire [2*N+1:0] c;            // c[2i+1:2i] = carry into trit i
    assign c[1:0] = ci;
    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_fa
            tfa u_fa (
                .a (a[2*i+1:2*i]),
                .b (b[2*i+1:2*i]),
                .ci(c[2*i+1:2*i]),
                .s (s[2*i+1:2*i]),
                .co(c[2*i+3:2*i+2])
            );
        end
    endgenerate
    assign co = c[2*N+1:2*N];
`ifdef FORMAL
    assign dbg_c = c;
`endif
endmodule

// tsub.v -- a - b via 2B1T negation = rail swap ({neg,pos} -> {pos,neg}); no extra logic
module tsub #(
    parameter integer N = 9
) (
    input  wire [2*N-1:0] a,
    input  wire [2*N-1:0] b,
    input  wire [1:0]     ci,
    output wire [2*N-1:0] s,
    output wire [1:0]     co
);
    wire [2*N-1:0] nb;
    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_neg
            assign nb[2*i+1:2*i] = {b[2*i], b[2*i+1]};
        end
    endgenerate
    tadd #(.N(N)) u_add (.a(a), .b(nb), .ci(ci), .s(s), .co(co));
endmodule
`default_nettype wire
