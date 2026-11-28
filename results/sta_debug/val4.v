// validation designs whose register-to-register paths use only LUT4/MUX2 cells
module val4 (input wire clk, output wire led);
    reg [127:0] lfsr = 128'h1;
    always @(posedge clk) lfsr <= {lfsr[126:0], lfsr[127] ^ lfsr[125]};
    reg [63:0] rin; reg [3:0] rout;
    always @(posedge clk) rin <= lfsr[63:0];
`ifdef V_PARITY
    wire [3:0] y = {^rin[63:0], ^rin[47:0], ^rin[31:0], ^rin[15:0]};
`elsif V_CMP
    wire [3:0] y = {rin[31:0] == rin[63:32], rin[15:0] > rin[31:16], rin[47:32] < rin[63:48], &rin[63:0]};
`else
    wire [3:0] y = {rin[5:0] == 6'd17 ? rin[6] : rin[7], ^(rin[23:8] & rin[39:24]), |rin[63:40], rin[3] ^ rin[9] ^ rin[27] ^ rin[44]};
`endif
    always @(posedge clk) rout <= y;
    assign led = ^rout;
endmodule
