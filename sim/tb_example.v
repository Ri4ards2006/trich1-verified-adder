// tb_example.v -- smoke test: README example 42 + 58 = 100 and random vectors vs. integer model
`timescale 1ns/1ps
module tb;
    localparam N = 9;
    reg  [2*N-1:0] a, b; reg [1:0] ci;
    wire [2*N-1:0] s;    wire [1:0] co;
    tadd #(.N(N)) dut (.a(a), .b(b), .ci(ci), .s(s), .co(co));

    function [2*N-1:0] enc(input integer v);           // int -> balanced ternary 2B1T
        integer k, r, x; reg [2*N-1:0] w;
        begin
            x = v; w = 0;
            for (k = 0; k < N; k = k + 1) begin
                r = x % 3; if (r < 0) r = r + 3;           // r in {0,1,2}
                if (r == 0)      begin w[2*k +: 2] = 2'b00; x = x / 3; end
                else if (r == 1) begin w[2*k +: 2] = 2'b01; x = (x - 1) / 3; end
                else             begin w[2*k +: 2] = 2'b10; x = (x + 1) / 3; end
            end
            enc = w;
        end
    endfunction
    function integer val(input [2*N-1:0] w);
        integer k, acc;
        begin acc = 0; for (k = N-1; k >= 0; k = k - 1) acc = acc*3 + (w[2*k] - w[2*k+1]); val = acc; end
    endfunction
    function integer tv(input [1:0] t); tv = t[0] - t[1]; endfunction

    integer i, errs, va, vb, vc, seed;
    initial begin
        errs = 0; seed = 32'h7121_0001;
        a = enc(42); b = enc(58); ci = 2'b00; #1;
        $display("example: val(a)=%0d val(b)=%0d -> val(s)=%0d co=%0d  s(2B1T,LSB-first bytes)=%h",
                 val(a), val(b), val(s), tv(co), s);
        for (i = 0; i < 200000; i = i + 1) begin
            va = ($random(seed) % 9842); vb = ($random(seed) % 9842); vc = ($random(seed) % 2);
            a = enc(va); b = enc(vb); ci = (vc == 1) ? 2'b01 : (vc == -1) ? 2'b10 : 2'b00; #1;
            if (val(s) + 19683*tv(co) !== va + vb + vc) begin
                errs = errs + 1;
                if (errs < 5) $display("MISMATCH a=%0d b=%0d c=%0d -> s=%0d co=%0d", va, vb, vc, val(s), tv(co));
            end
        end
        a = enc(9841); b = enc(1); ci = 2'b00; #1;
        $display("worst-case carry: 9841+1 -> val(s)=%0d co=%0d (expect -9841, +1)", val(s), tv(co));
        $display("random vectors: %0d, mismatches: %0d", i, errs);
        $finish;
    end
endmodule
