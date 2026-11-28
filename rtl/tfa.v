// tfa.v -- balanced-ternary full adder, 2B1T dual-rail encoding
// Trit code t[1:0] = {neg, pos}:  +1 = 2'b01, 0 = 2'b00, -1 = 2'b10, 2'b11 = INVALID
// Reference design for the TRICH-1 verification draft (independent of ternary_alu.v).
`default_nettype none
module tfa (
    input  wire [1:0] a,
    input  wire [1:0] b,
    input  wire [1:0] ci,
    output reg  [1:0] s,
    output reg  [1:0] co
);
    // value of one trit = pos - neg  (4-bit two's complement, range -1..+1)
    wire [3:0] va = {3'b000, a[0]}  - {3'b000, a[1]};
    wire [3:0] vb = {3'b000, b[0]}  - {3'b000, b[1]};
    wire [3:0] vc = {3'b000, ci[0]} - {3'b000, ci[1]};
    wire [3:0] x  = va + vb + vc;   // a+b+ci in -3..+3 (two's complement)

    always @* begin
        case (x)
            4'b1101: begin s = 2'b00; co = 2'b10; end // -3 =  0 + 3*(-1)
            4'b1110: begin s = 2'b01; co = 2'b10; end // -2 = +1 + 3*(-1)
            4'b1111: begin s = 2'b10; co = 2'b00; end // -1 = -1 + 3*0
            4'b0000: begin s = 2'b00; co = 2'b00; end //  0
`ifdef MUTANT
            4'b0001: begin s = 2'b00; co = 2'b00; end // deliberate bug for vacuity check
`else
            4'b0001: begin s = 2'b01; co = 2'b00; end // +1 = +1 + 3*0
`endif
            4'b0010: begin s = 2'b10; co = 2'b01; end // +2 = -1 + 3*(+1)
            4'b0011: begin s = 2'b00; co = 2'b01; end // +3 =  0 + 3*(+1)
            default: begin s = 2'b00; co = 2'b00; end // unreachable for valid inputs
        endcase
    end
endmodule
`default_nettype wire
