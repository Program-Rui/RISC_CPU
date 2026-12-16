`timescale 1ns/1ps

module tb_rf;

    // Parameter Settings
    parameter M = 3;
    parameter N = 2**M;
    parameter W = 16;
    parameter PERIOD = 20; 

    // Signal Declaration
    reg clk;
    reg wr_enable;
    reg [W-1:0] din;
    reg [M-1:0] rd_addra, rd_addrb, wr_addr;

    wire [W-1:0] douta, doutb;

    integer i;

    // DUT
    rf #(
        .M(M),
        .N(N),
        .W(W)
    ) DUT (
        .clk(clk),
        .wr_enable(wr_enable),
        .din(din),
        .rd_addra(rd_addra),
        .rd_addrb(rd_addrb),
        .wr_addr(wr_addr),
        .douta(douta),
        .doutb(doutb)
    );

    // Clock Generation
    initial clk = 1'b0;
    always #(PERIOD/2) clk = ~clk;

    // Write Task
    task write_reg;
        input [M-1:0] addr;
        input [W-1:0] data;
        begin
            @(negedge clk);
            wr_enable = 1'b1;
            wr_addr   = addr;
            din       = data;

            @(posedge clk);
            @(negedge clk);
            wr_enable = 1'b0;
        end
    endtask

    // Read and Check Task
    task check_read;
        input [M-1:0] addr_a, addr_b;
        input [W-1:0] exp_a, exp_b;
        begin
            rd_addra = addr_a;
            rd_addrb = addr_b;

            #(PERIOD/2);

            if ((douta === exp_a) &&
                (doutb === exp_b))
                $display("[PASS] R%0d = %h, R%0d = %h",
                         addr_a, douta, addr_b, doutb);
            else begin
                $display("[FAIL] R%0d: Expected=%h, Got=%h",
                         addr_a, exp_a, douta);

                $display("       R%0d: Expected=%h, Got=%h",
                         addr_b, exp_b, doutb);
            end
        end
    endtask

    // Main Test Vectors
    initial begin

        // Initialization
        wr_enable = 1'b0;
        din       = 0;
        wr_addr   = 0;
        rd_addra  = 0;
        rd_addrb  = 0;

        // TEST 1: Write All Registers
        $display("===== TEST 1: Register Write =====");

        for (i = 0; i < N; i = i + 1)
            write_reg(i, 16'h0001 + i);

        // TEST 2: Dual-Port Read
        $display("===== TEST 2: Dual-Port Read =====");

        for (i = 0; i < N; i = i + 1) begin

            @(negedge clk);

            check_read(
                i,
                N-1-i,
                16'h0001 + i,
                16'h0001 + N-1-i
            );

        end

        $display("===== Simulation Completed =====");

        $finish;

    end

endmodule
