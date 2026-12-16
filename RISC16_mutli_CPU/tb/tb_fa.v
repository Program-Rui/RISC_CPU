`timescale 1ns/1ps

module tb_full_adder;

    // Signal Declaration
    reg a, b, cin;
    wire s, cout;

    integer i;

    // DUT
    full_adder DUT (
        .a(a),
        .b(b),
        .cin(cin),
        .s(s),
        .cout(cout)
    );

    // Test Stimulus
    initial begin

        for (i = 0; i < 8; i = i + 1) begin
            {a, b, cin} = i;
            #10;
        end

        $finish;

    end

endmodule