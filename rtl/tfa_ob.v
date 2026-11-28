// tfa_ob.v -- balanced-ternary full adder, table style, encoding 'ob' (2 bits/trit)
// codes: -1 = 00, 0 = 01, +1 = 10; all other codes are don't-care
`default_nettype none
module tfa_ob (
    input  wire [1:0] a,
    input  wire [1:0] b,
    input  wire [1:0] ci,
    output reg  [1:0] s,
    output reg  [1:0] co
);
    always @* begin
        case ({a, b, ci})
            6'b000000: {s, co} = 4'b0100;
            6'b000001: {s, co} = 4'b1000;
            6'b000010: {s, co} = 4'b0001;
            6'b000100: {s, co} = 4'b1000;
            6'b000101: {s, co} = 4'b0001;
            6'b000110: {s, co} = 4'b0101;
            6'b001000: {s, co} = 4'b0001;
            6'b001001: {s, co} = 4'b0101;
            6'b001010: {s, co} = 4'b1001;
            6'b010000: {s, co} = 4'b1000;
            6'b010001: {s, co} = 4'b0001;
            6'b010010: {s, co} = 4'b0101;
            6'b010100: {s, co} = 4'b0001;
            6'b010101: {s, co} = 4'b0101;
            6'b010110: {s, co} = 4'b1001;
            6'b011000: {s, co} = 4'b0101;
            6'b011001: {s, co} = 4'b1001;
            6'b011010: {s, co} = 4'b0010;
            6'b100000: {s, co} = 4'b0001;
            6'b100001: {s, co} = 4'b0101;
            6'b100010: {s, co} = 4'b1001;
            6'b100100: {s, co} = 4'b0101;
            6'b100101: {s, co} = 4'b1001;
            6'b100110: {s, co} = 4'b0010;
            6'b101000: {s, co} = 4'b1001;
            6'b101001: {s, co} = 4'b0010;
            6'b101010: {s, co} = 4'b0110;
            default: {s, co} = 4'bxxxx;
        endcase
    end
endmodule

module tadd_ob #(
    parameter integer N = 9
) (
    input  wire [2*N-1:0] a,
    input  wire [2*N-1:0] b,
    input  wire [1:0]     ci,
    output wire [2*N-1:0] s,
    output wire [1:0]     co
);
    wire [2*N+1:0] c;
    assign c[1:0] = ci;
    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_fa
            tfa_ob u (.a(a[2*i +: 2]), .b(b[2*i +: 2]), .ci(c[2*i +: 2]),
                          .s(s[2*i +: 2]), .co(c[2*i+2 +: 2]));
        end
    endgenerate
    assign co = c[2*N +: 2];
endmodule
`default_nettype wire
