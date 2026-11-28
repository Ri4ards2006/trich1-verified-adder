`timescale 1ns/1ps
module tb; reg clk=0; always #18.5 clk=~clk; wire tx; wire [5:0] led;
 cin_repro d(.clk(clk), .uart_tx(tx), .led(led));
 always @(posedge clk) if (d.pub) $display("pub q1=%0d q2=%0d q3=%0d n=%0d", d.q1, d.q2, d.q3, d.qn);
 // decode UART
 integer i; reg [7:0] ch; initial begin forever begin @(negedge tx); #(8680/2); for(i=0;i<8;i=i+1) begin #8680; ch[i]=tx; end #8680; $write("%c",ch); end end
 initial begin #(37*400000); $finish; end
endmodule
