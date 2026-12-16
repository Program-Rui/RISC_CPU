`timescale 1ns/1ps

module tb_alu;

    // Parameter Settings
    parameter W = 16;
    parameter PERIOD = 30;

    // Signal Declaration
    reg [W-1:0] a, b;
    reg         cin;
    reg [1:0]   alu_op;

    wire [W-1:0] S;
    wire         N, Z, V, C;

    // DUT
    alu #(
        .W(W)
    ) DUT (
        .a(a),
        .b(b),
        .cin(cin),
        .alu_op(alu_op),
        .S(S),
        .N(N),
        .Z(Z),
        .V(V),
        .C(C)
    );

    // Test and Check Task
    task check_alu;
        input [1:0]   op;
        input [W-1:0] data_a, data_b;
        input         carry_in;
        input [W-1:0] exp_S;
        input [3:0]   exp_NZVC;

        begin
            alu_op = op;
            a      = data_a;
            b      = data_b;
            cin    = carry_in;

            #PERIOD;

            if ((S === exp_S) &&
                ({N,Z,V,C} === exp_NZVC))
                $display("[PASS] OP=%b A=%h B=%h Cin=%b S=%h NZVC=%b",
                         alu_op, a, b, cin, S, {N,Z,V,C});
            else begin
                $display("[FAIL] OP=%b A=%h B=%h Cin=%b",
                         alu_op, a, b, cin);
                $display("       Expected: S=%h NZVC=%b",
                         exp_S, exp_NZVC);
                $display("       Got:      S=%h NZVC=%b",
                         S, {N,Z,V,C});
            end
        end
    endtask

    // Main Test Vectors
    initial begin

        // Initialization
        a      = 0;
        b      = 0;
        cin    = 0;
        alu_op = 0;

        #PERIOD;

        // TEST 1: ADD
        $display("===== TEST 1: ADD =====");

        check_alu(2'b00, 16'h0005, 16'h0003, 0, 16'h0008, 4'b0000);
        check_alu(2'b00, 16'hFFFF, 16'h0001, 0, 16'h0000, 4'b0101);
        check_alu(2'b00, 16'h7FFF, 16'h0001, 0, 16'h8000, 4'b1010);

        // TEST 2: ADC
        $display("===== TEST 2: ADC =====");

        check_alu(2'b01, 16'h0005, 16'h0003, 0, 16'h0008, 4'b0000);
        check_alu(2'b01, 16'h0005, 16'h0003, 1, 16'h0009, 4'b0000);
        check_alu(2'b01, 16'hFFFF, 16'h0000, 1, 16'h0000, 4'b0101);

        // TEST 3: SUB
        $display("===== TEST 3: SUB =====");

        check_alu(2'b10, 16'h0005, 16'h0003, 0, 16'h0002, 4'b0001);
        check_alu(2'b10, 16'h0003, 16'h0005, 0, 16'hFFFE, 4'b1000);
        check_alu(2'b10, 16'h0005, 16'h0005, 0, 16'h0000, 4'b0101);
        check_alu(2'b10, 16'h8000, 16'h0001, 0, 16'h7FFF, 4'b0011);

        // TEST 4: SBB
        $display("===== TEST 4: SBB =====");

        check_alu(2'b11, 16'h0005, 16'h0003, 0, 16'h0001, 4'b0001);
        check_alu(2'b11, 16'h0005, 16'h0003, 1, 16'h0002, 4'b0001);

        $display("===== Simulation Completed =====");

        $finish;

    end

endmodule