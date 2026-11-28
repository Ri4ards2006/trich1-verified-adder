// tadd_trich.v -- N-trit ripple chain built from TRICH-1's own cell ternary_alu (op = ADD)
// Source of ternary_alu.v: github.com/Ri4ards2006/Ternary-trich- (commit 8b8e737), unmodified.
// Same module name/ports as rtl/tadd.v, so all testbenches and wrappers are reused unchanged.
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
    wire [2*N+1:0] c;
    assign c[1:0] = ci;
    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_cell
            ternary_alu u_cell (
                .a     (a[2*i+1:2*i]),
                .b     (b[2*i+1:2*i]),
`ifdef MISWIRE_DEMO
                .c_in  ((i == 4) ? 2'b00 : c[2*i+1:2*i]),   // negative control: broken carry wire
`else
                .c_in  (c[2*i+1:2*i]),
`endif
                .op    (3'd0),               // OP_ADD
                .result(s[2*i+1:2*i]),
                .c_out (c[2*i+3:2*i+2])
            );
        end
    endgenerate
    assign co = c[2*N+1:2*N];
`ifdef FORMAL
    assign dbg_c = c;
`endif
endmodule
`default_nettype wire
