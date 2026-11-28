// tadd_props.sv -- formal properties for the N-trit 2B1T ripple adder
// P1 (correctness): val(s) + 3^N * val(co) == val(a) + val(b) + val(ci)
// P2 (validity):    no output trit ever carries the invalid code 2'b11
// A1 (assumption):  all input trits are valid
`default_nettype none
module tadd_props #(
    parameter integer N = 9
) (
    input wire [2*N-1:0] a,
    input wire [2*N-1:0] b,
    input wire [1:0]     ci
);
    wire [2*N-1:0] s;
    wire [1:0]     co;
    tadd #(.N(N)) dut (.a(a), .b(b), .ci(ci), .s(s), .co(co));

    localparam integer P3N = 3 ** N;

    function automatic signed [31:0] tval(input [1:0] t);
        tval = $signed({31'd0, t[0]}) - $signed({31'd0, t[1]});
    endfunction

    function automatic signed [31:0] wval(input [2*N-1:0] w);
        integer k;
        reg signed [31:0] acc;
        begin
            acc = 0;
            for (k = N - 1; k >= 0; k = k - 1)
                acc = acc * 3 + tval(w[2*k +: 2]);
            wval = acc;
        end
    endfunction

    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_valid
            always @* begin
                assume (!(a[2*i] & a[2*i+1]));
                assume (!(b[2*i] & b[2*i+1]));
                assert (!(s[2*i] & s[2*i+1]));          // P2
            end
        end
    endgenerate

    always @* begin
        assume (!(ci[0] & ci[1]));
        assert (!(co[0] & co[1]));                       // P2 (carry out)
        assert (wval(s) + P3N * tval(co)
                == wval(a) + wval(b) + tval(ci));        // P1
    end
endmodule
`default_nettype wire
