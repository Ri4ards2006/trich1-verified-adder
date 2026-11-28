// tfa_props.sv -- local (cell-level) specification of the 2B1T balanced-ternary full adder
// C1 + Lemma 3 (uniqueness): any cell satisfying this spec computes exactly the Lean FA function.
`default_nettype none
module tfa_props (
    input wire [1:0] a,
    input wire [1:0] b,
    input wire [1:0] ci
);
    wire [1:0] s, co;
    tfa dut (.a(a), .b(b), .ci(ci), .s(s), .co(co));

    function automatic signed [7:0] tv(input [1:0] t);
        tv = $signed({7'd0, t[0]}) - $signed({7'd0, t[1]});
    endfunction

    always @* begin
        assume (!(a[0]  & a[1]));
        assume (!(b[0]  & b[1]));
        assume (!(ci[0] & ci[1]));
        assert (!(s[0]  & s[1]));                                   // validity of sum trit
        assert (!(co[0] & co[1]));                                  // validity of carry trit
        assert (tv(s) + 8'sd3 * tv(co) == tv(a) + tv(b) + tv(ci));  // local arithmetic spec
    end
endmodule
`default_nettype wire
