`timescale 1ns/1ps
module tb;
  reg clk = 0; always #5 clk = ~clk;
  wire tx; wire [5:0] led;
  bist_top dut(.clk(clk), .uart_tx(tx), .led(led));
  integer i;
  initial begin
    for (i = 0; i < 20; i = i + 1) begin
      repeat (2000) @(posedge clk);
      $display("cyc=%0d err=%0d vcnt=%0d", (i+1)*2000, dut.err, dut.vcnt);
    end
    $finish;
  end
endmodule
