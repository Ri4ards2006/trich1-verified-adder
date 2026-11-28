// uart_tx.v -- 8N1 transmitter, DIV = clk / baud
`default_nettype none
module uart_tx #(
    parameter integer DIV = 234                  // 27 MHz / 115200 = 234.4
) (
    input  wire       clk,
    input  wire       start,                     // pulse: send data
    input  wire [7:0] data,
    output reg        tx = 1'b1,
    output wire       busy
);
    reg [9:0]  sh  = 10'h3ff;
    reg [3:0]  cnt = 4'd0;
    reg [15:0] div = 16'd0;
    assign busy = (cnt != 4'd0);
    always @(posedge clk) begin
        if (!busy) begin
            if (start) begin
                sh  <= {1'b1, data, 1'b0};       // stop, data (LSB first), start
                cnt <= 4'd10;
                div <= 16'd0;
            end
        end else if (div == DIV - 1) begin
            div <= 16'd0;
            tx  <= sh[0];
            sh  <= {1'b1, sh[9:1]};
            cnt <= cnt - 4'd1;
        end else begin
            div <= div + 16'd1;
        end
        if (!busy && !start) tx <= 1'b1;
    end
endmodule
`default_nettype wire
