// bist_top.v -- on-chip exhaustive self-test of a 9-trit 2B1T adder at the PLL test clock.
//
// The counter enumerates all 3^19 inputs (a, b, c0) exactly once per run, in 2B1T, while
// binary shadow counters (A, B, C) track the same vector as integers. A pipelined decoder turns
// the registered DUT output into val(s) + 3^9 * tv(c9) and compares it with A + B + C - 3^9.
// Results go out on the UART (27 MHz domain) after every run; runs repeat forever.
//
// Build options (Yosys -D):
//   PLL_IDIV/PLL_FBDIV/PLL_ODIV  rPLL settings (f = 27 MHz * (FBDIV+1) / (IDIV+1))
//   F_KHZ, DUT_ID                reported verbatim
//   PINGPONG                     control mode: two DUT copies, each gets two clock periods,
//                                while counter, decoder and checker still run at full rate
//   SIM                          no PLL (testbench drives clk = test clock)
//   NO_BIST_DUT                  DUT replaced by registered pass-through (checker-only STA)
`default_nettype none
`ifndef F_KHZ
`define F_KHZ 27000
`endif
`ifndef DUT_ID
`define DUT_ID 0
`endif
module bist_top (
    input  wire       clk,          // 27 MHz crystal (pin 52)
    output wire       uart_tx,      // to BL702 USB-UART (pin 17)
    output wire [5:0] led           // active low (pins 10, 11, 13, 14, 15, 16)
);
    localparam integer N = 9;
    localparam integer P3N = 19683;
`ifdef PINGPONG
    localparam integer LDUT = 2, MODE = 1;
`else
    localparam integer LDUT = 1, MODE = 0;
`endif

    // ------------------------------------------------------------------ clocks
    wire clk_t, lock;
`ifdef SIM
    assign clk_t = clk;
    reg [3:0] lk = 4'd0;
    always @(posedge clk) if (lk != 4'hf) lk <= lk + 4'd1;
    assign lock = (lk == 4'hf);
`else
    rPLL #(
        .FCLKIN("27"), .DEVICE("GW1NR-9C"),
        .IDIV_SEL(`PLL_IDIV), .FBDIV_SEL(`PLL_FBDIV), .ODIV_SEL(`PLL_ODIV),
        .DYN_IDIV_SEL("false"), .DYN_FBDIV_SEL("false"), .DYN_ODIV_SEL("false"),
        .PSDA_SEL("0000"), .DYN_DA_EN("false"), .DUTYDA_SEL("1000"),
        .CLKOUT_FT_DIR(1'b1), .CLKOUTP_FT_DIR(1'b1), .CLKOUT_DLY_STEP(0), .CLKOUTP_DLY_STEP(0),
        .CLKFB_SEL("internal"), .CLKOUT_BYPASS("false"), .CLKOUTP_BYPASS("false"),
        .CLKOUTD_BYPASS("false"), .DYN_SDIV_SEL(2), .CLKOUTD_SRC("CLKOUT"), .CLKOUTD3_SRC("CLKOUT")
    ) u_pll (
        .CLKOUT(clk_t), .LOCK(lock), .CLKOUTP(), .CLKOUTD(), .CLKOUTD3(),
        .CLKIN(clk), .CLKFB(1'b0), .FBDSEL(6'b0), .IDSEL(6'b0), .ODSEL(6'b0),
        .DUTYDA(4'b0), .PSDA(4'b0), .FDLY(4'b0), .RESET(1'b0), .RESET_P(1'b0)
    );
`endif

    reg [2:0] rs = 3'b000;                       // reset synchroniser (test clock domain)
    always @(posedge clk_t or negedge lock)
        if (!lock) rs <= 3'b000; else rs <= {rs[1:0], 1'b1};
    reg rst = 1'b1;                              // registered copy: no logic between reset and fan-out
    always @(posedge clk_t) rst <= ~rs[2];

    // ------------------------------------------------------------------ counter (19 trits)
    // digit i = D[2i+1:2i] = {n,p}: -1 = 10 -> 0 = 00 -> +1 = 01 -> -1 (wrap, carry)
    reg  [2*19-1:0] D;
    wire [18:0]     pb;
    genvar gi;
    generate for (gi = 0; gi < 19; gi = gi + 1) begin : g_pb
        assign pb[gi] = D[2*gi];
    end endgenerate
    integer k;
    function [1:0] nxt(input [1:0] d);
        nxt = (d == 2'b10) ? 2'b00 : (d == 2'b00) ? 2'b01 : 2'b10;
    endfunction
    // Carry structure: digits 0..2 (27 states) increment directly; digits j >= 3 increment when
    // digits 0..2 are all +1 (LOW) and digits 3..j-1 are all +1 (T[j]). Digits >= 3 change at most
    // every 27 cycles, so T may lag by up to 26 cycles: it is a pipelined AND chain, one 2-input
    // AND per register, latency j - 3 <= 16. Every counter path is at most two LUT levels.
    reg  [19:3] T;
    reg         LOW;                             // digits 0..2 all +1 now (registered one cycle ahead)
    // The binary shadow counters wrap on their own registered terminal-count flags (computed one
    // cycle ahead), independently of the ternary digits; any disagreement shows up as errors.
    reg         a_tc, b_tc, c_tc;                // A == 19682, B == 19682, C == 2 (registered)
    wire        wrapA = a_tc;                    // digits 0..8 all +1
    wire        wrapB = a_tc & b_tc;             // digits 0..17 all +1
    wire        lastv = a_tc & b_tc & c_tc;      // all 19 digits +1: last vector of the run
    always @(posedge clk_t) begin
        // digits 1, 2 cannot change while digit 0 is 0, so they are already final one cycle early
        LOW  <= (rst | restart) ? 1'b0 : (D[1:0] == 2'b00) & pb[1] & pb[2];
        T[3] <= 1'b1;
        for (k = 4; k <= 19; k = k + 1) T[k] <= T[k-1] & pb[k-1];
    end
    reg        run;                              // counter state is a valid vector
    reg [14:0] A, B;                             // shadow indices: val(a) = A - 9841, val(b) = B - 9841
    reg [1:0]  C;                                // c0 = C - 1
    reg        restart;
    always @(posedge clk_t) begin
        if (rst || restart) begin
            for (k = 0; k < 19; k = k + 1) D[2*k +: 2] <= 2'b10;
            A <= 15'd0; B <= 15'd0; C <= 2'd0;
            a_tc <= 1'b0; b_tc <= 1'b0; c_tc <= 1'b0;
            run <= ~rst;
        end else begin                           // free-running: no enable fan-out on the counter
            D[1:0] <= nxt(D[1:0]);
            if (pb[0])         D[3:2] <= nxt(D[3:2]);
            if (pb[0] & pb[1]) D[5:4] <= nxt(D[5:4]);
            for (k = 3; k < 19; k = k + 1)
                if (LOW & T[k]) D[2*k +: 2] <= nxt(D[2*k +: 2]);
            A    <= wrapA ? 15'd0 : A + 15'd1;
            a_tc <= (A == 15'd19681);                        // A will be 19682 next cycle
            if (wrapA) begin
                B    <= wrapB ? 15'd0 : B + 15'd1;
                b_tc <= (B == 15'd19681);
            end
            if (wrapB) begin
                C    <= lastv ? 2'd0 : C + 2'd1;
                c_tc <= (C == 2'd1);
            end
            if (lastv) run <= 1'b0;
        end
    end

    // ------------------------------------------------------------------ DUT
    wire [2*N-1:0] ya, yb;
    wire [1:0]     ca, cb;
    reg  [4*N+1:0] rin_a, rin_b;
    reg  [2*N+1:0] rout;
    reg            ph;                           // ping-pong phase
`ifdef NO_BIST_DUT
    assign ya = rin_a[2*N-1:0] ^ rin_a[4*N-1:2*N]; assign ca = rin_a[4*N+1:4*N];
    assign yb = ya; assign cb = ca;
`else
    tadd #(.N(N)) dut_a (.a(rin_a[2*N-1:0]), .b(rin_a[4*N-1:2*N]), .ci(rin_a[4*N+1:4*N]), .s(ya), .co(ca));
`ifdef PINGPONG
    tadd #(.N(N)) dut_b (.a(rin_b[2*N-1:0]), .b(rin_b[4*N-1:2*N]), .ci(rin_b[4*N+1:4*N]), .s(yb), .co(cb));
`else
    assign yb = ya; assign cb = ca;
`endif
`endif
    always @(posedge clk_t) begin
        ph <= rst ? 1'b0 : ~ph;
`ifdef PINGPONG
        if (!ph) rin_a <= D; else rin_b <= D;    // each copy holds its input for two cycles
        rout <= ph ? {cb, yb} : {ca, ya};        // and is sampled two cycles after loading
`else
        rin_a <= D;
        rout  <= {ca, ya};
`endif
    end

    // ------------------------------------------------------------------ expected value
    reg [15:0] ab;  reg [1:0] cd;  reg [16:0] abc;  reg signed [17:0] xexp;
    always @(posedge clk_t) begin
        ab   <= {1'b0, A} + {1'b0, B};                       // e1
        cd   <= C;
        abc  <= {1'b0, ab} + {15'd0, cd};                    // e2
        xexp <= $signed({1'b0, abc}) - 18'sd19683;           // e3: A + B + C - 3^9
    end

    // ------------------------------------------------------------------ decoder of the DUT output
    function [13:0] w3(input [2:0] bits, input integer scale);   // scale * (b0 + 3 b1 + 9 b2)
        w3 = scale * (bits[0] + 3 * bits[1] + 9 * bits[2]);
    endfunction
    wire [8:0] sp, sn;
    generate for (gi = 0; gi < N; gi = gi + 1) begin : g_rail
        assign sp[gi] = rout[2*gi];
        assign sn[gi] = rout[2*gi+1];
    end endgenerate
    reg [13:0] p0, p1, p2, n0, n1, n2;  reg [1:0] cr1, cr2, cr3;
    reg [13:0] pa, pb2, na, nb2;  reg [14:0] pp, nn;
    reg signed [15:0] vv;  reg signed [16:0] ct;  reg signed [17:0] yy;
    always @(posedge clk_t) begin
        p0 <= w3(sp[2:0], 1);  p1 <= w3(sp[5:3], 27);  p2 <= w3(sp[8:6], 729);   // d1
        n0 <= w3(sn[2:0], 1);  n1 <= w3(sn[5:3], 27);  n2 <= w3(sn[8:6], 729);
        cr1 <= rout[2*N+1:2*N];
        pa <= p0 + p1;  pb2 <= p2;  na <= n0 + n1;  nb2 <= n2;  cr2 <= cr1;     // d2
        pp <= {1'b0, pa} + {1'b0, pb2};  nn <= {1'b0, na} + {1'b0, nb2};  cr3 <= cr2;  // d3
        vv <= $signed({1'b0, pp}) - $signed({1'b0, nn});                          // d4
        ct <= cr3[0] ? 17'sd19683 : cr3[1] ? -17'sd19683 : 17'sd0;
        yy <= vv + ct;                                                            // d5
    end

    // ------------------------------------------------------------------ alignment and compare
    // valid:  counter(t) -> rin(t+1) -> rout(t+1+LDUT) -> d1..d5 -> yy at t+6+LDUT
    // xexp at t+3 -> delay 3+LDUT ; shadow indices for the first-fail record: delay 6+LDUT
    localparam integer LY = 6 + LDUT;
    reg [LY:0]        vd;
    reg [17:0]        xd [0:3+LDUT];
    reg [31:0]        idx_d [0:LY];
    integer m;
    always @(posedge clk_t) begin
        vd <= {vd[LY-1:0], run & ~rst & ~restart};
        xd[0] <= xexp;
        for (m = 1; m <= 3 + LDUT; m = m + 1) xd[m] <= xd[m-1];
        idx_d[0] <= {C, A, B};
        for (m = 1; m <= LY; m = m + 1) idx_d[m] <= idx_d[m-1];
    end
    wire [17:0] x_al = xd[2+LDUT];
    wire        v_al = vd[LY-1];

    reg        eql, eqh, vq;  reg [31:0] miq;
    reg        mm, mv;  reg [31:0] mi;
    reg [31:0] err, vcnt, ffi;  reg ffv;
    always @(posedge clk_t) begin
        eql <= (x_al[8:0] == yy[8:0]);  eqh <= (x_al[17:9] == yy[17:9]);
        vq  <= v_al;  miq <= idx_d[LY-1];
        mm <= vq & ~(eql & eqh);
        mv <= vq;
        mi <= miq;
        if (rst || restart) begin
            err <= 32'd0; vcnt <= 32'd0; ffv <= 1'b0; ffi <= 32'hffffffff;
        end else begin
            if (mv) vcnt <= vcnt + 32'd1;
            if (mm) err <= err + 32'd1;
            if (mm && !ffv) begin ffv <= 1'b1; ffi <= mi; end
        end
    end

    // ------------------------------------------------------------------ run control and results
    // Slow control FSM (one transition per run); every decision uses registered signals only,
    // so these paths stay short and never limit the test clock (checker-only STA, Sec. V-G).
    localparam [2:0] S_START = 3'd0, S_RUN = 3'd1, S_DRAIN = 3'd2, S_PUB = 3'd3, S_RESTART = 3'd4, S_WAIT = 3'd5;
    reg [2:0]  st;
    reg [4:0]  drain;
    reg [15:0] runs;
    reg        idle_q;
    reg [31:0] r_err, r_vcnt, r_ffi;  reg [15:0] r_run;  reg r_tog;  reg sticky_fail;
    reg        bad_q;
    always @(posedge clk_t) begin
        idle_q  <= ~run & ~restart & (vd == 0) & ~mm & ~mv;
        bad_q   <= (err != 32'd0) | (vcnt != 32'd1162261467);
        restart <= 1'b0;
        if (rst) begin
            st <= S_START; drain <= 5'd0; runs <= 16'd0; r_tog <= 1'b0; sticky_fail <= 1'b0;
            r_err <= 32'd0; r_vcnt <= 32'd0; r_ffi <= 32'hffffffff; r_run <= 16'd0;
        end else begin
            case (st)
                S_START:   begin restart <= 1'b1; st <= S_WAIT; end         // first run after configuration
                S_WAIT:    begin drain <= 5'd0; if (run) st <= S_RUN; end    // run has started
                S_RUN:     begin drain <= 5'd0; if (idle_q) st <= S_DRAIN; end
                S_DRAIN:   begin drain <= drain + 5'd1; if (drain == 5'd31) st <= S_PUB; end
                S_PUB:     begin                                           // counters are stable here
                               r_err <= err; r_vcnt <= vcnt; r_ffi <= ffi; r_run <= runs;
                               sticky_fail <= sticky_fail | bad_q;
                               st <= S_RESTART;
                           end
                default:   begin                                           // S_RESTART
                               r_tog <= ~r_tog; runs <= runs + 16'd1;
                               restart <= 1'b1; st <= S_WAIT;
                           end
            endcase
        end
    end
    reg [24:0] hb = 25'd0;
    always @(posedge clk_t) hb <= hb + 25'd1;

    // ------------------------------------------------------------------ report (27 MHz domain)
    reg [2:0] ts = 3'b000;  reg [3:0] settle = 4'd0;
    reg [31:0] q_err, q_vcnt, q_ffi;  reg [15:0] q_run;  reg have = 1'b0;
    reg [6:0] ci = 7'd0;  reg sending = 1'b0;  reg go = 1'b0;  reg [7:0] dbyte = 8'h0a;
    wire busy;
    always @(posedge clk) begin
        ts <= {ts[1:0], r_tog};
        go <= 1'b0;
        if (ts[2] != ts[1]) settle <= 4'd1;                  // new result: wait, then copy
        else if (settle != 4'd0) begin
            settle <= settle + 4'd1;
            if (settle == 4'd15) begin
                q_err <= r_err; q_vcnt <= r_vcnt; q_ffi <= r_ffi; q_run <= r_run;
                have <= 1'b1; sending <= 1'b1; ci <= 7'd0; settle <= 4'd0;
            end
        end
        if (sending && !busy && !go) begin
            go <= 1'b1;
            dbyte <= chr;                                    // character of the current index
            if (ci == 7'd71) sending <= 1'b0; else ci <= ci + 7'd1;
        end
    end
    function [7:0] hx(input [3:0] v);
        hx = (v < 4'd10) ? 8'd48 + v : 8'd55 + v;
    endfunction
    localparam [23:0] FK = `F_KHZ;
    wire pass = (q_err == 32'd0) && (q_vcnt == 32'd1162261467);
    reg [7:0] chr;
    always @* begin
        // "TB d=1 m=0 f=0186A0 r=0000 v=4546B3DB e=00000000 i=FFFFFFFF s=1 n=9 ##\r\n" (72 chars)
        case (ci)
            0: chr = "T";  1: chr = "B";  2: chr = " ";  3: chr = "d";  4: chr = "=";
            5: chr = hx(`DUT_ID);  6: chr = " ";  7: chr = "m";  8: chr = "=";  9: chr = hx(MODE);
            10: chr = " "; 11: chr = "f"; 12: chr = "=";
            13: chr = hx(FK[23:20]); 14: chr = hx(FK[19:16]); 15: chr = hx(FK[15:12]);
            16: chr = hx(FK[11:8]);  17: chr = hx(FK[7:4]);   18: chr = hx(FK[3:0]);
            19: chr = " "; 20: chr = "r"; 21: chr = "=";
            22: chr = hx(q_run[15:12]); 23: chr = hx(q_run[11:8]); 24: chr = hx(q_run[7:4]); 25: chr = hx(q_run[3:0]);
            26: chr = " "; 27: chr = "v"; 28: chr = "=";
            29: chr = hx(q_vcnt[31:28]); 30: chr = hx(q_vcnt[27:24]); 31: chr = hx(q_vcnt[23:20]); 32: chr = hx(q_vcnt[19:16]);
            33: chr = hx(q_vcnt[15:12]); 34: chr = hx(q_vcnt[11:8]);  35: chr = hx(q_vcnt[7:4]);   36: chr = hx(q_vcnt[3:0]);
            37: chr = " "; 38: chr = "e"; 39: chr = "=";
            40: chr = hx(q_err[31:28]); 41: chr = hx(q_err[27:24]); 42: chr = hx(q_err[23:20]); 43: chr = hx(q_err[19:16]);
            44: chr = hx(q_err[15:12]); 45: chr = hx(q_err[11:8]);  46: chr = hx(q_err[7:4]);   47: chr = hx(q_err[3:0]);
            48: chr = " "; 49: chr = "i"; 50: chr = "=";
            51: chr = hx(q_ffi[31:28]); 52: chr = hx(q_ffi[27:24]); 53: chr = hx(q_ffi[23:20]); 54: chr = hx(q_ffi[19:16]);
            55: chr = hx(q_ffi[15:12]); 56: chr = hx(q_ffi[11:8]);  57: chr = hx(q_ffi[7:4]);   58: chr = hx(q_ffi[3:0]);
            59: chr = " "; 60: chr = "s"; 61: chr = "="; 62: chr = pass ? "1" : "0";
            63: chr = " "; 64: chr = "n"; 65: chr = "="; 66: chr = "9";
            67: chr = " "; 68: chr = "#"; 69: chr = "#";
            70: chr = 8'h0d; default: chr = 8'h0a;
        endcase
    end
    uart_tx #(.DIV(234)) u_tx (.clk(clk), .start(go), .data(dbyte), .tx(uart_tx), .busy(busy));

    // ------------------------------------------------------------------ LEDs (active low)
    reg [2:0] sf = 3'b000;
    always @(posedge clk) sf <= {sf[1:0], sticky_fail};
    assign led[0] = ~lock;                       // PLL locked
    assign led[1] = ~hb[24];                     // test clock alive (blinks)
    assign led[2] = ~have;                       // at least one run reported
    assign led[3] = ~(have & pass);              // last run passed
    assign led[4] = ~(have & ~pass);             // last run failed
    assign led[5] = ~sf[2];                      // any run failed since configuration
endmodule
`default_nettype wire
