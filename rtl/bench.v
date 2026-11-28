// bench.v -- register-to-register timing wrapper (LFSR stimulus -> DUT -> XOR-reduced LED)
// Purpose: post-P&R Fmax estimate of the DUT path only. Not a functional test.
// Width via macros: -DNTRITS=<n> (ternary, default 9) or -DBINARY -DWBITS=<w> (default 15).
`ifndef NTRITS
`define NTRITS 9
`endif
`ifndef WBITS
`define WBITS 15
`endif
`default_nettype none
module bench (
    input  wire clk,
    output wire led
);
`ifdef BINARY
    localparam integer W  = `WBITS;
    localparam integer IW = 2*W + 1, OW = W + 1;
`else
    localparam integer N  = `NTRITS;
    localparam integer IW = 4*N + 2, OW = 2*N + 2;
`endif
    reg [126:0] lfsr = 127'h1;                    // x^127 + x^126 + 1
    always @(posedge clk) lfsr <= {lfsr[125:0], lfsr[126] ^ lfsr[125]};

    wire [IW-1:0] raw = lfsr[IW-1:0];
    wire [IW-1:0] stim;
    genvar i;
`ifdef BINARY
    assign stim = raw;
`else
    generate for (i = 0; i < IW/2; i = i + 1) begin : g_v        // force valid 2B1T codes (11 -> 01)
        assign stim[2*i+1:2*i] = {raw[2*i+1] & ~raw[2*i], raw[2*i]};
    end endgenerate
`endif
    reg  [IW-1:0] rin;
    reg  [OW-1:0] rout;
    wire [OW-1:0] y;
    always @(posedge clk) begin
        rin  <= stim;
        rout <= y;
    end
`ifdef BINARY
    badd #(.W(W)) dut (.a(rin[W-1:0]), .b(rin[2*W-1:W]), .ci(rin[2*W]), .s(y[W-1:0]), .co(y[W]));
`else
    tadd #(.N(N)) dut (.a(rin[2*N-1:0]), .b(rin[4*N-1:2*N]), .ci(rin[4*N+1:4*N]),
                       .s(y[2*N-1:0]), .co(y[2*N+1:2*N]));
`endif
    assign led = ^rout;
endmodule
`default_nettype wire
