// tfa_oh.v -- balanced-ternary full adder, table style, encoding 'oh' (3 bits/trit)
// codes: -1 = 100, 0 = 010, +1 = 001; all other codes are don't-care
`default_nettype none
module tfa_oh (
    input  wire [2:0] a,
    input  wire [2:0] b,
    input  wire [2:0] ci,
    output reg  [2:0] s,
    output reg  [2:0] co
);
    always @* begin
        case ({a, b, ci})
            9'b100100100: {s, co} = 6'b010100;
            9'b100100010: {s, co} = 6'b001100;
            9'b100100001: {s, co} = 6'b100010;
            9'b100010100: {s, co} = 6'b001100;
            9'b100010010: {s, co} = 6'b100010;
            9'b100010001: {s, co} = 6'b010010;
            9'b100001100: {s, co} = 6'b100010;
            9'b100001010: {s, co} = 6'b010010;
            9'b100001001: {s, co} = 6'b001010;
            9'b010100100: {s, co} = 6'b001100;
            9'b010100010: {s, co} = 6'b100010;
            9'b010100001: {s, co} = 6'b010010;
            9'b010010100: {s, co} = 6'b100010;
            9'b010010010: {s, co} = 6'b010010;
            9'b010010001: {s, co} = 6'b001010;
            9'b010001100: {s, co} = 6'b010010;
            9'b010001010: {s, co} = 6'b001010;
            9'b010001001: {s, co} = 6'b100001;
            9'b001100100: {s, co} = 6'b100010;
            9'b001100010: {s, co} = 6'b010010;
            9'b001100001: {s, co} = 6'b001010;
            9'b001010100: {s, co} = 6'b010010;
            9'b001010010: {s, co} = 6'b001010;
            9'b001010001: {s, co} = 6'b100001;
            9'b001001100: {s, co} = 6'b001010;
            9'b001001010: {s, co} = 6'b100001;
            9'b001001001: {s, co} = 6'b010001;
            default: {s, co} = 6'bxxxxxx;
        endcase
    end
endmodule

module tadd_oh #(
    parameter integer N = 9
) (
    input  wire [3*N-1:0] a,
    input  wire [3*N-1:0] b,
    input  wire [2:0]     ci,
    output wire [3*N-1:0] s,
    output wire [2:0]     co
);
    wire [3*N+2:0] c;
    assign c[2:0] = ci;
    genvar i;
    generate
        for (i = 0; i < N; i = i + 1) begin : g_fa
            tfa_oh u (.a(a[3*i +: 3]), .b(b[3*i +: 3]), .ci(c[3*i +: 3]),
                          .s(s[3*i +: 3]), .co(c[3*i+3 +: 3]));
        end
    endgenerate
    assign co = c[3*N +: 3];
endmodule
`default_nettype wire
