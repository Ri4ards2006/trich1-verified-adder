// does nextpnr-himbaechel-gowin time paths through LUT1/LUT2/LUT3 cells?
module lutk (input wire clk, input wire [3:0] din, output wire [3:0] dout);
    reg [3:0] r0, r1;
    always @(posedge clk) r0 <= din;            // input register
`ifdef K1
    wire [3:0] y = ~r0;                                         // LUT1 x4
`elsif K2
    wire [3:0] y = {r0[0] & r0[1], r0[1] ^ r0[2], r0[2] | r0[3], r0[3] & ~r0[0]};   // LUT2 x4
`elsif K3
    wire [3:0] y = {^r0[2:0], &r0[3:1], r0[0] ? r0[1] : r0[2], |r0[3:1]};          // LUT3 x4
`else
    wire [3:0] y = {^r0, &r0, |r0, r0[0] ^ (r0[1] & r0[2] | r0[3])};               // LUT4 x4
`endif
    always @(posedge clk) r1 <= y;              // output register
    assign dout = r1;
endmodule
