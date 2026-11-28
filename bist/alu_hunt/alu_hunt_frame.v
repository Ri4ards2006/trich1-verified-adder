`default_nettype none
// Shared testbench frame for alu_hunt (27 MHz, no PLL, UART 115200 8N1)
// Instantiates dut_u (Verilog operators -> Yosys ALU mapping) and ref_u (pure gate reference).
module alu_hunt_top #(
    parameter [15:0] TAG = "A1",
    parameter integer OUT_W = 33
) (
    input  wire       clk,
    output wire       uart_tx,
    output wire [5:0] led
);
    reg [3:0] rc = 4'd0;
    always @(posedge clk) if (rc != 4'hf) rc <= rc + 4'd1;
    wire rst = (rc != 4'hf);

    // 17-bit sweep counter (131072 cycles/sweep, ~4.85 ms @ 27 MHz)
    reg [16:0] pos = 17'd0;
    wire sweep_start = (pos == 17'd0);
    always @(posedge clk) pos <= rst ? 17'd0 : pos + 17'd1;

    // Deterministic 32-bit LFSR stimulus (reset every sweep) + edge-case injection
    reg [31:0] lfsr_a = 32'hACE1_1234;
    reg [31:0] lfsr_b = 32'hBEEF_5678;
    wire fb_a = lfsr_a[31] ^ lfsr_a[21] ^ lfsr_a[1] ^ lfsr_a[0];
    wire fb_b = lfsr_b[31] ^ lfsr_b[21] ^ lfsr_b[1] ^ lfsr_b[0];

    (* keep *) reg [31:0] ra_d = 32'd0, rb_d = 32'd0;
    (* keep *) reg        ren_d = 1'b0, rsrst_d = 1'b1;
    // Delay ref inputs by 1 cycle so ABC9 cannot merge combinational u_dut and u_ref!
    (* keep *) reg [31:0] ra_r = 32'd0, rb_r = 32'd0;
    (* keep *) reg        ren_r = 1'b0, rsrst_r = 1'b1;

    always @(posedge clk) begin
        ra_r    <= ra_d;
        rb_r    <= rb_d;
        ren_r   <= ren_d;
        rsrst_r <= rsrst_d;
        if (rst || sweep_start) begin
            lfsr_a  <= 32'hACE1_1234;
            lfsr_b  <= 32'hBEEF_5678;
            ra_d    <= 32'hFFFF_FFFF; rb_d    <= 32'h0000_0001;
            ren_d   <= 1'b1;          rsrst_d <= 1'b1;
        end else begin
            lfsr_a <= {lfsr_a[30:0], fb_a};
            lfsr_b <= {lfsr_b[30:0], fb_b};
            // Mix edge cases (equal, +/-1, all-ones, const 19683) with LFSR values
            case (pos[3:0])
                4'h0: begin ra_d <= 32'hFFFF_FFFF; rb_d <= 32'h0000_0001; end
                4'h1: begin ra_d <= 32'h0000_0000; rb_d <= 32'h0000_0001; end
                4'h2: begin ra_d <= lfsr_a;        rb_d <= lfsr_a;        end
                4'h3: begin ra_d <= 32'd19683;     rb_d <= 32'd19683;     end
                default: begin ra_d <= lfsr_a;     rb_d <= lfsr_b;        end
            endcase
            ren_d   <= lfsr_a[0] | lfsr_b[0];
            rsrst_d <= (pos[9:0] == 10'd0);
        end
    end

    (* keep *) wire [OUT_W-1:0] y_dut;
    (* keep *) wire [OUT_W-1:0] y_ref;

    dut_mod u_dut (.clk(clk), .srst(rsrst_d), .en(ren_d), .a(ra_d), .b(rb_d), .y(y_dut));
    ref_mod u_ref (.clk(clk), .srst(rsrst_r), .en(ren_r), .a(ra_r), .b(rb_r), .y(y_ref));

    (* keep *) reg [OUT_W-1:0] q_dut  = {OUT_W{1'b0}};
    (* keep *) reg [OUT_W-1:0] q_dut2 = {OUT_W{1'b0}};
    (* keep *) reg [OUT_W-1:0] q_ref  = {OUT_W{1'b0}};
    reg mismatch = 1'b0;
    reg v0 = 1'b0, v1 = 1'b0, v2 = 1'b0, v3 = 1'b0;

    always @(posedge clk) begin
        q_dut    <= y_dut;
        q_dut2   <= q_dut;
        q_ref    <= y_ref;
        mismatch <= |(q_dut2 ^ q_ref);
        v0       <= ~rst;
        v1       <= v0;
        v2       <= v1;
        v3       <= v2;
    end

    reg [16:0] cpos = 17'd0;
    always @(posedge clk) cpos <= rst ? 17'd0 : (v3 ? cpos + 17'd1 : cpos);
    wire last = v3 & (cpos == 17'h1ffff);

    reg [23:0] ecnt = 24'd0, q_err = 24'd0;
    reg [15:0] nsw = 16'd0, qn = 16'd0;
    reg        pub = 1'b0;

    always @(posedge clk) begin
        pub <= 1'b0;
        if (rst) begin
            ecnt <= 24'd0;
        end else if (v3) begin
            if (last) begin
                q_err <= ecnt + {23'd0, mismatch};
                qn    <= nsw;
                nsw   <= nsw + 16'd1;
                pub   <= 1'b1;
                ecnt  <= 24'd0;
            end else begin
                ecnt  <= ecnt + {23'd0, mismatch};
            end
        end
    end

    function [7:0] hx(input [3:0] n);
        hx = (n < 10) ? (8'h30 + n) : (8'h41 + n - 10);
    endfunction

    // "AH A1 E=000000 N=0000\r\n" = 23 bytes = 184 bits
    reg [183:0] line;
    reg [4:0]   ci = 5'd0;
    reg         sending = 1'b0;
    reg         go = 1'b0;
    reg [7:0]   db = 8'h0a;
    wire        busy;

    always @(posedge clk) begin
        go <= 1'b0;
        if (pub && !sending) begin
            line <= {"AH ", TAG, " E=",
                     hx(q_err[23:20]), hx(q_err[19:16]), hx(q_err[15:12]),
                     hx(q_err[11:8]),  hx(q_err[7:4]),   hx(q_err[3:0]),
                     " N=",
                     hx(qn[15:12]), hx(qn[11:8]), hx(qn[7:4]), hx(qn[3:0]),
                     8'h0d, 8'h0a};
            sending <= 1'b1;
            ci      <= 5'd0;
        end else if (sending && !busy && !go) begin
            db <= line[183 - 8*ci -: 8];
            go <= 1'b1;
            if (ci == 5'd22) sending <= 1'b0;
            else ci <= ci + 5'd1;
        end
    end

    uart_tx u_tx (.clk(clk), .start(go), .data(db), .tx(uart_tx), .busy(busy));

    reg [24:0] hb = 25'd0;
    always @(posedge clk) hb <= hb + 25'd1;
    reg sticky = 1'b0;
    always @(posedge clk) if (pub && (q_err != 24'd0)) sticky <= 1'b1;
    assign led = ~{sticky, 3'b000, (q_err != 24'd0), hb[24]};
endmodule
