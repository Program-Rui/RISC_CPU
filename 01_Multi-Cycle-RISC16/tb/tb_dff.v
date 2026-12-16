`timescale 1ns/1ps

module tb_dff;

    // Parameter Settings
    parameter W = 16;
    parameter PERIOD = 10;

    // Signal Declaration
    reg clk;
    reg ce;
    reg [W-1:0] din;
    wire [W-1:0] dout;

    // DUT
    dff #(
        .W(W)
    ) DUT (
        .clk(clk),
        .ce(ce),
        .din(din),
        .dout(dout)
    );

    // Clock Generation
    initial clk = 1'b0;
    always #(PERIOD/2) clk = ~clk;

    // Test Stimulus
    initial begin

        ce  = 0;
        din = 16'h0000;
        #PERIOD;

        // Test 1: Write Data
        ce  = 1;
        din = 16'hAAAA;
        #PERIOD;

        // Test 2: Write Data
        ce  = 1;
        din = 16'hBBBB;
        #PERIOD;

        // Test 3: Hold Data
        ce  = 0;
        din = 16'hCCCC;
        #PERIOD;

        // Test 4: Hold Data
        ce  = 0;
        din = 16'hDDDD;
        #PERIOD;

        // Test 5: Write Data
        ce  = 1;
        din = 16'hFFFF;
        #PERIOD;

        $finish;

    end

endmodule