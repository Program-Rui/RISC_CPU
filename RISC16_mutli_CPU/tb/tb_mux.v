`timescale 1ns/1ps

module tb_mux8to1;

    // Parameter Settings
    parameter W = 16;

    // Signal Declaration
    reg [W-1:0] d0,d1,d2,d3,d4,d5,d6,d7;
    reg [2:0] sel;
    wire [W-1:0] dout;

    integer i;

    // DUT
    mux8to1 #(
        .W(W)
    ) DUT (
        .d0(d0),
        .d1(d1),
        .d2(d2),
        .d3(d3),
        .d4(d4),
        .d5(d5),
        .d6(d6),
        .d7(d7),
        .sel(sel),
        .dout(dout)
    );

    // Test Stimulus
    initial begin

        d0 = 16'h1111;
        d1 = 16'h2222;
        d2 = 16'h3333;
        d3 = 16'h4444;
        d4 = 16'h5555;
        d5 = 16'h6666;
        d6 = 16'h7777;
        d7 = 16'h8888;

        // Test All Selection Modes
        for (i = 0; i < 8; i = i + 1) begin
            sel = i;
            #10;
        end

        $finish;

    end

endmodule