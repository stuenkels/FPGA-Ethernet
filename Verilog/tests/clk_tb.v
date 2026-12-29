`timescale 1ns / 1ps

module clk_wiz_0_tb;

    reg reset;
    wire locked, clk_out1, clk_out2;
    reg clk;

    localparam time CLK_PERIOD = 10ns; // 100 MHz clock

    clk_wiz_0 dut (
        .clk_in1(clk),
        .clk_out1(clk_out1),
        .clk_out2(clk_out2),
        .reset(reset),
        .locked(locked)
    );

    always #(CLK_PERIOD/2) clk = ~clk;

    initial begin
        clk   = 1'b0;
        reset = 1'b1;

        #50ns;
        reset = 1'b0;

        // Wait for signal to lock
        wait (locked);

        #1000ns;
        $finish;
    end

endmodule