// cin_repro.v -- minimal silicon test for ALU carry chains whose carry-in comes from logic
// (Tang Nano 9K, 27 MHz, no PLL). Every cycle a new (a, b, cin) out of 2^17 combinations is
// added three ways on ALU carry chains and compared with a gate-level ripple reference:
//   E1: a + b + cin          -> chain head with CIN driven by logic   (suspected broken)
//   E2: {a,cin} + {b,cin}    -> same sum, cin folded into an extra LSB, constant CIN (workaround)
//   E3: a + b                -> constant CIN = 0                       (control)
// After each sweep of 2^17 vectors one line goes out on the UART (115200 8N1):
//   "CIN E1=xxxxxx E2=xxxxxx E3=xxxxxx N=xxxx\r\n"   (hex mismatch counts per sweep, sweep number)
// Expected on correct silicon: E1 = E2 = E3 = 000000.
`default_nettype none
module cin_repro (input wire clk, output wire uart_tx, output wire [5:0] led);
    reg [3:0] rc = 4'd0;
    always @(posedge clk) if (rc != 4'hf) rc <= rc + 4'd1;
    wire rst = (rc != 4'hf);

    reg [16:0] cnt = 17'd0;
    always @(posedge clk) cnt <= rst ? 17'd0 : cnt + 17'd1;

    reg [7:0] ra, rb; reg rci;
    always @(posedge clk) begin ra <= cnt[7:0]; rb <= cnt[15:8]; rci <= cnt[16]; end

    function [8:0] rca(input [7:0] x, input [7:0] y, input c);   // gate-level ripple reference
        integer i; reg cc;
        begin
            cc = c;
            for (i = 0; i < 8; i = i + 1) begin
                rca[i] = x[i] ^ y[i] ^ cc;
                cc = (x[i] & y[i]) | (cc & (x[i] ^ y[i]));
            end
            rca[8] = cc;
        end
    endfunction

    // explicit ALU chains, instantiated exactly as Yosys' gowin arith_map does (ALU_MODE 2, I3 = 1: add)
    wire [8:0] s_logic, s_c0; wire [9:0] s_trick;
    alu_chain #(8) c_logic (.a(ra), .b(rb), .cin(rci), .y(s_logic));                       // CIN from logic
    alu_chain #(9) c_trick (.a({ra, rci}), .b({rb, rci}), .cin(1'b0), .y(s_trick));        // constant CIN
    alu_chain #(8) c_zero  (.a(ra), .b(rb), .cin(1'b0), .y(s_c0));                         // constant CIN
    wire [8:0] r_ref   = rca(ra, rb, rci);
    wire [8:0] r_ref0  = rca(ra, rb, 1'b0);

    // register every result first: keeps synthesis from proving the comparisons constant
    (* keep *) reg [8:0] q_logic, q_c0, q_ref, q_ref0; (* keep *) reg [9:0] q_trick;
    reg m1, m2, m3, v0, v1, v2;
    always @(posedge clk) begin
        q_logic <= s_logic; q_trick <= s_trick; q_c0 <= s_c0; q_ref <= r_ref; q_ref0 <= r_ref0;
        m1 <= (q_logic != q_ref);
        m2 <= (q_trick[9:1] != q_ref);
        m3 <= (q_c0 != q_ref0);
        v0 <= ~rst; v1 <= v0; v2 <= v1;            // compare result valid three cycles after cnt
    end
    // sweep boundary: cnt wrapped two cycles ago
    reg [16:0] pos = 17'd0;
    always @(posedge clk) pos <= rst ? 17'd0 : (v2 ? pos + 17'd1 : pos);
    wire last = v2 & (pos == 17'h1ffff);

    reg [23:0] e1, e2, e3, q1, q2, q3; reg [15:0] nsw = 16'd0, qn; reg pub = 1'b0;
    always @(posedge clk) begin
        pub <= 1'b0;
        if (rst) begin e1 <= 0; e2 <= 0; e3 <= 0; end
        else if (v2) begin
            if (last) begin
                q1 <= e1 + m1; q2 <= e2 + m2; q3 <= e3 + m3; qn <= nsw; nsw <= nsw + 16'd1; pub <= 1'b1;
                e1 <= 0; e2 <= 0; e3 <= 0;
            end else begin
                e1 <= e1 + m1; e2 <= e2 + m2; e3 <= e3 + m3;
            end
        end
    end

    // UART line: 42 characters
    function [7:0] hx(input [3:0] n); hx = (n < 10) ? 8'h30 + n : 8'h41 + n - 10; endfunction
    reg [335:0] line; reg [5:0] ci = 6'd0; reg sending = 1'b0; reg go = 1'b0; reg [7:0] db = 8'h0a;
    wire busy;
    always @(posedge clk) begin
        go <= 1'b0;
        if (pub && !sending) begin
            line <= {"CIN E1=", hx(q1[23:20]), hx(q1[19:16]), hx(q1[15:12]), hx(q1[11:8]), hx(q1[7:4]), hx(q1[3:0]),
                     " E2=",    hx(q2[23:20]), hx(q2[19:16]), hx(q2[15:12]), hx(q2[11:8]), hx(q2[7:4]), hx(q2[3:0]),
                     " E3=",    hx(q3[23:20]), hx(q3[19:16]), hx(q3[15:12]), hx(q3[11:8]), hx(q3[7:4]), hx(q3[3:0]),
                     " N=",     hx(qn[15:12]), hx(qn[11:8]), hx(qn[7:4]), hx(qn[3:0]), 8'h0d, 8'h0a};
            sending <= 1'b1; ci <= 6'd0;
        end else if (sending && !busy && !go) begin
            db <= line[335 - 8*ci -: 8]; go <= 1'b1;
            if (ci == 6'd41) sending <= 1'b0; else ci <= ci + 6'd1;
        end
    end
    uart_tx u_tx (.clk(clk), .start(go), .data(db), .tx(uart_tx), .busy(busy));

    reg [24:0] hb = 25'd0; always @(posedge clk) hb <= hb + 25'd1;
    reg sticky = 1'b0; always @(posedge clk) if (pub && (q1 != 0 || q2 != 0 || q3 != 0)) sticky <= 1'b1;
    assign led = ~{sticky, 3'b000, (q1 != 0), hb[24]};   // active low: led0 heartbeat, led1 E1!=0, led5 any error
endmodule

module alu_chain #(parameter integer W = 8) (input wire [W-1:0] a, b, input wire cin, output wire [W:0] y);
    wire [W:0] c;
    assign c[0] = cin;
    genvar i;
    generate for (i = 0; i < W; i = i + 1) begin : g
        ALU #(.ALU_MODE(2)) alu (.I0(a[i]), .I1(b[i]), .I3(1'b1), .CIN(c[i]), .COUT(c[i+1]), .SUM(y[i]));
    end endgenerate
    assign y[W] = c[W];
endmodule
