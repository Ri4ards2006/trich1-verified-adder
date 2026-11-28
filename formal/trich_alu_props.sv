// trich_alu_props.sv -- formal specification of TRICH-1's 1-trit cell ternary_alu (all 7 ops)
// tv(t) = pos - neg reads 2'b11 as 0, exactly like the cell's own input decoding.
`default_nettype none
module trich_alu_props (
    input wire [1:0] a,
    input wire [1:0] b,
    input wire [1:0] c_in,
    input wire [2:0] op
);
    wire [1:0] result, c_out;
    ternary_alu dut (.a(a), .b(b), .c_in(c_in), .op(op), .result(result), .c_out(c_out));

    function automatic signed [7:0] tv(input [1:0] t);
        tv = $signed({7'd0, t[0]}) - $signed({7'd0, t[1]});
    endfunction
    function automatic signed [7:0] bal3(input signed [7:0] x);   // balanced residue mod 3
        reg signed [7:0] r;
        begin
            r = x % 8'sd3;
            if (r < 0) r = r + 8'sd3;
            if (r == 8'sd2) r = -8'sd1;
            bal3 = r;
        end
    endfunction
    function automatic signed [7:0] smin(input signed [7:0] x, input signed [7:0] y);
        smin = (x < y) ? x : y;
    endfunction
    function automatic signed [7:0] smax(input signed [7:0] x, input signed [7:0] y);
        smax = (x > y) ? x : y;
    endfunction
    function automatic signed [7:0] sabs(input signed [7:0] x);
        sabs = (x < 0) ? -x : x;
    endfunction

    wire valid_in = !(a[0] & a[1]) && !(b[0] & b[1]) && !(c_in[0] & c_in[1]);
    wire signed [7:0] va = tv(a), vb = tv(b), vc = tv(c_in), vr = tv(result), vo = tv(c_out);

    always @* begin
        // P2: outputs are always valid -- for ALL inputs and ALL ops (no assumption)
        assert (!(result[0] & result[1]));
        assert (!(c_out[0] & c_out[1]));
`ifdef XOR_VS_GO
        // software consistency: Go core/gates.go TernaryXOR (a == b -> 0, else +1)
        if (valid_in && op == 3'd4) assert (vr == ((va == vb) ? 8'sd0 : 8'sd1));
`elsif ADD_NO_A1
        // robustness: ADD satisfies P1 even for the reserved code (read as 0)
        if (op == 3'd0) assert (vr + 8'sd3 * vo == va + vb + vc);
`else
        if (valid_in) begin
            case (op)
                3'd0: assert (vr + 8'sd3 * vo == va + vb + vc);              // ADD  (P1)
                3'd1: assert (vr == smin(va, vb) && vo == 0);                // MIN
                3'd2: assert (vr == smax(va, vb) && vo == 0);                // MAX
                3'd3: assert (vr == -va && vo == 0);                         // INV
                3'd4: assert (vr == bal3(sabs(va - vb)) && vo == 0);         // XOR (as commented in RTL)
                3'd5: assert (vr == bal3(va + 8'sd1) && vo == 0);            // CYC
                3'd6: assert (vr == va * vb && vo == 0);                     // MUL
                default: assert (result == 2'b00 && c_out == 2'b00);         // op = 7
            endcase
        end
`endif
    end
endmodule
`default_nettype wire
