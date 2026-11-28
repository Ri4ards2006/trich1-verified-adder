// tadd_witness.sv -- compositional (certificate-based) check of an N-trit ripple adder.
// The DUT exposes a witness carry vector dbg_c (only under FORMAL). SMT checks
//   (W1) the local cell equation  tv(s_i) + 3 tv(c_{i+1}) = tv(a_i) + tv(b_i) + tv(c_i)  for every i,
//   (W2) validity of every s_i and c_{i+1},
//   (W3) the endpoints c_0 = ci and c_N = co.
// W1-W3 are exactly the hypotheses of the relational ripple theorem (Lean), which then yields P3
// for this N. The argument does not depend on what dbg_c "is": it is only a certificate.
`default_nettype none
module tadd_witness #(
    parameter integer N = 9
) (
    input wire [2*N-1:0] a,
    input wire [2*N-1:0] b,
    input wire [1:0]     ci
);
    wire [2*N-1:0] s;
    wire [1:0]     co;
    wire [2*N+1:0] c;
    tadd #(.N(N)) dut (.a(a), .b(b), .ci(ci), .s(s), .co(co), .dbg_c(c));

    function automatic signed [7:0] tv(input [1:0] t);
        tv = $signed({7'd0, t[0]}) - $signed({7'd0, t[1]});
    endfunction

    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_cell
            always @* begin
                assume (!(a[2*i] & a[2*i+1]));                                   // A1
                assume (!(b[2*i] & b[2*i+1]));
                assert (tv(s[2*i +: 2]) + 8'sd3 * tv(c[2*i+2 +: 2])
                        == tv(a[2*i +: 2]) + tv(b[2*i +: 2]) + tv(c[2*i +: 2]));  // W1
                assert (!(s[2*i] & s[2*i+1]));                                   // W2
                assert (!(c[2*i+2] & c[2*i+3]));
            end
        end
    endgenerate

    always @* begin
        assume (!(ci[0] & ci[1]));
        assert (c[1:0] == ci);                                                    // W3
        assert (c[2*N+1:2*N] == co);
    end
endmodule
`default_nettype wire
