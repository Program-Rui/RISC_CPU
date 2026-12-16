`timescale 1ns/1ps

module tb_decoder3to8;

    // Signal Declaration
    reg en;
    reg [2:0] addr;
    wire [7:0] y;

    integer i;

    // DUT
    decoder3to8 DUT (
        .en(en),
        .addr(addr),
        .y(y)
    );

    // Test Stimulus
    initial begin

        en = 0;
        addr = 0;
        #10;

        // Test Enable = 1
        en = 1;

        for (i = 0; i < 8; i = i + 1) begin
            addr = i;
            #10;
        end

        // Test Enable = 0
        en = 0;
        #10;

        $finish;

    end

endmodule