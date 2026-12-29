`timescale 1ns / 1ps

// Evaluating the clock wizard output
module clk_wiz_0_tb;

reg reset;
wire locked, clk_out;
reg clk;

clk_wiz_0 dut (
    .clk_in1(clk),
    .clk_out1(clk_out),
    .reset(reset),
    .locked(locked)
);

initial begin
    clk = 1;
    reset = 0'b0;

    #50 reset = 00;

    #200;
    $finish;
end

always begin
   clk = #1 ~clk;
end
endmodule
