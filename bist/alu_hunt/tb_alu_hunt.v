`timescale 1ns/1ps
module tb_alu_hunt;
    reg clk = 1'b0;
    always #18 clk = ~clk;
    wire uart_tx;
    wire [5:0] led;
    `TOP_MOD dut (.clk(clk), .uart_tx(uart_tx), .led(led));
    integer cyc;
    initial begin
        for (cyc = 0; cyc < 131200; cyc = cyc + 1) begin
            @(posedge clk);
            if (dut.u.pub) begin
                $display("SIM_SWEEP err=%0d n=%0d", dut.u.q_err, dut.u.qn);
                if (dut.u.q_err != 0) $fatal(1, "RTL sim mismatch!");
                $finish;
            end
        end
        $fatal(1, "Timeout waiting for sweep");
    end
endmodule
