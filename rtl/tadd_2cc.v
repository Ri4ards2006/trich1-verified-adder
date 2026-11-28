// tadd_2cc.v -- N-trit balanced-ternary adder on two binary carry chains (2B1T, LSB = trit 0)
//
// Idea (paper Sec. VI-B): with u = a + 1 and v = b + 1 in {0,1,2}, chain 1 adds u + v in
// unbalanced ternary, whose carry k is binary; chain 2 converts the unbalanced digits w back to
// balanced ternary, again with a binary carry k'. Per position
//     u + v + k = w + 3 k_next          (chain 1, generate u+v>=3, propagate u+v==2)
//     w + k'    = s + 3 k'_next         (chain 2, generate w==2,   propagate w==1)
// so s + 3 c_next = a + b + c with the ternary carry c = k + k' - 1 (Lean: dual_chain_local).
// Each chain is written as one binary addition G + (G|P) + carry_in, which Yosys maps onto the
// FPGA's hard carry chain; the carry into position i is recovered as SUM_i ^ P_i.
// Carry-in c0 in {-1,0,+1} enters as (k0, k0') = (0,0), (1,0), (1,1).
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
  , output wire [2*N+1:0] dbg_c          // witness: ternary carries c_i = k_i + k'_i - 1 (2B1T)
`endif
);
    wire k0  = ~ci[1];                    // c0 >= 0
    wire kp0 =  ci[0];                    // c0 == +1
    wire [N-1:0] g1, p1, g2, p2;
    wire [N-1:0] k, kp;                   // binary carries INTO position i
    wire [2*N-1:0] w;                     // unbalanced digits, 2 bits each (0, 1, 2)

    // ---- chain 1: unbalanced addition u + v + k ------------------------------------
    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_gp1
            wire pa = a[2*i], na = a[2*i+1], pb = b[2*i], nb = b[2*i+1];
            assign g1[i] = (pa & ~nb) | (pb & ~na);                       // ta + tb >= 1
            assign p1[i] = (~pa & ~na & ~pb & ~nb) | (pa & nb) | (na & pb); // ta + tb == 0
        end
    endgenerate
    wire [N:0] sum1 = {1'b0, g1} + {1'b0, g1 | p1} + {{N{1'b0}}, k0};
    assign k = sum1[N-1:0] ^ p1;
    wire kN = sum1[N];

    generate
        for (i = 0; i < N; i = i + 1) begin : g_w
            reg [1:0] wi;
            always @* begin
                case ({a[2*i+1], a[2*i], b[2*i+1], b[2*i], k[i]})
                5'b00000: wi = 2'd2;   // ta=+0 tb=+0 k=0
                5'b00001: wi = 2'd0;   // ta=+0 tb=+0 k=1
                5'b00010: wi = 2'd0;   // ta=+0 tb=+1 k=0
                5'b00011: wi = 2'd1;   // ta=+0 tb=+1 k=1
                5'b00100: wi = 2'd1;   // ta=+0 tb=-1 k=0
                5'b00101: wi = 2'd2;   // ta=+0 tb=-1 k=1
                5'b01000: wi = 2'd0;   // ta=+1 tb=+0 k=0
                5'b01001: wi = 2'd1;   // ta=+1 tb=+0 k=1
                5'b01010: wi = 2'd1;   // ta=+1 tb=+1 k=0
                5'b01011: wi = 2'd2;   // ta=+1 tb=+1 k=1
                5'b01100: wi = 2'd2;   // ta=+1 tb=-1 k=0
                5'b01101: wi = 2'd0;   // ta=+1 tb=-1 k=1
                5'b10000: wi = 2'd1;   // ta=-1 tb=+0 k=0
                5'b10001: wi = 2'd2;   // ta=-1 tb=+0 k=1
                5'b10010: wi = 2'd2;   // ta=-1 tb=+1 k=0
                5'b10011: wi = 2'd0;   // ta=-1 tb=+1 k=1
                5'b10100: wi = 2'd0;   // ta=-1 tb=-1 k=0
                5'b10101: wi = 2'd1;   // ta=-1 tb=-1 k=1
                    default: wi = 2'bxx;          // reserved input codes (excluded by A1)
                endcase
            end
            assign w[2*i+1:2*i] = wi;
            assign g2[i] = (wi == 2'd2);
            assign p2[i] = (wi == 2'd1);
        end
    endgenerate

    // ---- chain 2: unbalanced -> balanced conversion w + k' ---------------------------
    wire [N:0] sum2 = {1'b0, g2} + {1'b0, g2 | p2} + {{N{1'b0}}, kp0};
`ifdef MISWIRE_DEMO
    assign kp = (sum2[N-1:0] ^ p2) & ~({{(N-1){1'b0}}, 1'b1} << 4);   // negative control: cut k' at trit 4
`else
    assign kp = sum2[N-1:0] ^ p2;
`endif
    wire kpN = sum2[N];

    generate
        for (i = 0; i < N; i = i + 1) begin : g_s
            reg [1:0] s_i;
            always @* begin
                case ({w[2*i+1:2*i], kp[i]})
                3'b000: s_i = 2'b00;   // w=0 k'=0 -> s=+0
                3'b001: s_i = 2'b01;   // w=0 k'=1 -> s=+1
                3'b010: s_i = 2'b01;   // w=1 k'=0 -> s=+1
                3'b011: s_i = 2'b10;   // w=1 k'=1 -> s=-1
                3'b100: s_i = 2'b10;   // w=2 k'=0 -> s=-1
                3'b101: s_i = 2'b00;   // w=2 k'=1 -> s=+0
                    default: s_i = 2'bxx;
                endcase
            end
            assign s[2*i+1:2*i] = s_i;
        end
    endgenerate

    assign co = {~kN & ~kpN, kN & kpN};             // c_N = k_N + k'_N - 1

`ifdef FORMAL
    generate
        for (i = 0; i < N; i = i + 1) begin : g_wit
            assign dbg_c[2*i+1:2*i] = {~k[i] & ~kp[i], k[i] & kp[i]};
        end
    endgenerate
    assign dbg_c[2*N+1:2*N] = co;
`endif
endmodule
`default_nettype wire
