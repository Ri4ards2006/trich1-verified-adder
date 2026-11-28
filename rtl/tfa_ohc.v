// tfa_ohc.v -- one-hot {n,z,p} full adder built from the 2B1T table cell plus rail conversion
// Shows that a one-hot cell can always be reduced to 2B1T + one NOR per output trit.
`default_nettype none
module tfa_ohc (
    input  wire [2:0] a, b, ci,
    output wire [2:0] s, co
);
    wire [1:0] s2, c2;
    tfa u (.a({a[2], a[0]}), .b({b[2], b[0]}), .ci({ci[2], ci[0]}), .s(s2), .co(c2));
    assign s  = {s2[1], ~(s2[1] | s2[0]), s2[0]};
    assign co = {c2[1], ~(c2[1] | c2[0]), c2[0]};
endmodule
`default_nettype wire
