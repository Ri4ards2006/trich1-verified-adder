// tb_trich_invalid.v -- all 4x4x4 input codes x 8 ops of TRICH-1 ternary_alu, printed as CSV
`timescale 1ns/1ps
module tb;
    reg [1:0] a, b, c; reg [2:0] op; wire [1:0] r, co;
    ternary_alu dut (.a(a), .b(b), .c_in(c), .op(op), .result(r), .c_out(co));
    integer i;
    initial begin
        $display("op,a,b,c,result,c_out");
        for (i = 0; i < 512; i = i + 1) begin
            {op, a, b, c} = i[8:0]; #1;
            $display("%0d,%b,%b,%b,%b,%b", op, a, b, c, r, co);
        end
        $finish;
    end
endmodule
