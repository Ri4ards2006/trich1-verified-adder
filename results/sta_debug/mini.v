// minimal STA reproducers: registered inputs -> logic -> registered output
module mini (input wire clk, output wire led);
    reg [127:0] lfsr = 128'h1;
    always @(posedge clk) lfsr <= {lfsr[126:0], lfsr[127] ^ lfsr[125]};
    reg  [11:0] rin;
    reg  [3:0]  rout;
    always @(posedge clk) rin <= lfsr[11:0];
`ifdef T_ADD_REG      // A: ALU add straight into register
    wire [3:0] y = rin[3:0] + rin[7:4];
`elsif T_ADD_LUT      // B: ALU add, then LUT logic, then register
    wire [3:0] x = rin[3:0] + rin[7:4];
    wire [3:0] y = {x[3] ^ rin[8], x[2] & rin[9], x[1] | rin[10], ~x[0] ^ rin[11]};
`elsif T_ADD3         // C: three-operand add (two chained ALU adders)
    wire [3:0] y = rin[3:0] + rin[7:4] + rin[11:8];
`elsif T_LUT_ADD      // D: LUT logic feeding an ALU add
    wire [3:0] p = rin[3:0] ^ rin[11:8];
    wire [3:0] y = p + rin[7:4];
`endif
    always @(posedge clk) rout <= y;
    assign led = ^rout;
endmodule
