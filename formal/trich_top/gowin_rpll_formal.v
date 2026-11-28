// formal-only stand-in for gowin_rpll: the pixel clock is the input clock, PLL always locked
module gowin_rpll (input wire clk_in, input wire rst_n, output wire clk_p5, output wire clk_pix, output wire lock);
    assign clk_p5 = clk_in; assign clk_pix = clk_in; assign lock = 1'b1;
endmodule
