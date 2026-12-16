`timescale 1ns/1ps

module tb_memory;

    // Parameter Settings
    parameter M = 8;
    parameter N = 2**M;
    parameter W = 16;
    parameter PERIOD = 20;

    // Signal Declaration
    reg clk;
    reg wr_enable;
    reg [M-1:0] addr;
    reg [W-1:0] din;

    wire [W-1:0] dout;

    // DUT
    memory #(
        .M(M),
        .N(N),
        .W(W)
    ) DUT (
        .clk(clk),
        .wr_enable(wr_enable),
        .addr(addr),
        .din(din),
        .dout(dout)
    );

    // Clock Generation
    initial clk = 1'b0;
    always #(PERIOD/2) clk = ~clk;

    // Write Task
    task write_mem;
        input [M-1:0] address;
        input [W-1:0] data;

        begin
            @(negedge clk);
            wr_enable = 1;
            addr      = address;
            din       = data;

            @(posedge clk);
            #1;
            wr_enable = 0;
        end
    endtask

    // Read and Check Task
    task check_mem;
        input [M-1:0] address;
        input [W-1:0] exp_data;

        begin
            @(negedge clk);
            wr_enable = 0;
            addr      = address;

            #1;

            if (dout === exp_data)
                $display("[PASS] ADDR=%h DOUT=%h",
                         addr, dout);
            else begin
                $display("[FAIL] ADDR=%h", addr);
                $display("       Expected: %h", exp_data);
                $display("       Got:      %h", dout);
            end
        end
    endtask

    // Main Test Vectors
    initial begin

        // Initialization
        wr_enable = 0;
        addr      = 0;
        din       = 0;

        #PERIOD;

        // TEST 1: Basic Write / Read
        $display("===== TEST 1: Basic Write / Read =====");

        write_mem(8'h01, 16'hAAAA);
        write_mem(8'h02, 16'hBBBB);

        check_mem(8'h01, 16'hAAAA);
        check_mem(8'h02, 16'hBBBB);

        // TEST 2: Boundary Address
        $display("===== TEST 2: Boundary Address =====");

        write_mem(8'h00, 16'h1234);
        write_mem(8'hFF, 16'h5678);

        check_mem(8'h00, 16'h1234);
        check_mem(8'hFF, 16'h5678);

        // TEST 3: Overwrite
        $display("===== TEST 3: Overwrite =====");

        write_mem(8'h01, 16'hCCCC);
        check_mem(8'h01, 16'hCCCC);

        // TEST 4: Write Disable
        $display("===== TEST 4: Write Disable =====");

        @(negedge clk);
        wr_enable = 0;
        addr      = 8'h01;
        din       = 16'hFFFF;

        @(posedge clk);
        #1;

        check_mem(8'h01, 16'hCCCC);

        $display("===== Simulation Completed =====");

        $finish;

    end

endmodule