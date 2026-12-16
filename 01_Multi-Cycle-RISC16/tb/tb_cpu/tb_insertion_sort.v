`timescale 1ns/1ps

module tb_insertion_sort;
    parameter PERIOD = 40;
    parameter MAX_CYCLES = 10000;
    localparam SETTLE = PERIOD/4;

    reg clk, reset_n, test_normal, ext_we;
    reg [15:0] ext_addr, ext_data;
    wire [15:0] mem_out, OutR;
    wire done;
    integer tests, errors, cases, case_errors, before_errors;
    integer cycles, i, out_count;
    reg [15:0] last_out;
    reg [15:0] expected_out [0:1];
    integer expected_count;

    cpu DUT (
        .clk(clk), .reset_n(reset_n),
        .test_normal(test_normal), .ext_we(ext_we),
        .ext_addr(ext_addr), .ext_data(ext_data),
        .mem_out(mem_out), .OutR(OutR), .done(done)
    );

    initial clk = 1'b0;
    always #(PERIOD/2) clk = ~clk;

    // External memory access: 1 = test mode; 0 = CPU mode.
    // Apply inputs at falling edge and sample after rising edge.
    task write_mem;
        input [15:0] addr, data;
        begin
            @(negedge clk);
            test_normal = 1'b1;
            ext_we = 1'b1;
            ext_addr = addr;
            ext_data = data;
            @(posedge clk); #(SETTLE);
        end
    endtask

    task check16;
        input [8*48-1:0] label;
        input [15:0] actual, expected;
        begin
            tests = tests + 1;
            if (actual !== expected) begin
                errors = errors + 1;
                $display("[%0t] %0s FAIL: expected=%04h actual=%04h",
                         $realtime, label, expected, actual);
            end else
                $display("[%0t] %0s PASS: %04h", $realtime, label, actual);
        end
    endtask

    task check_mem;
        input [15:0] addr, expected;
        begin
            @(negedge clk);
            test_normal = 1'b1;
            ext_we = 1'b0;
            ext_addr = addr;
            @(posedge clk); #(SETTLE);
            tests = tests + 1;
            if (mem_out !== expected) begin
                errors = errors + 1;
                $display("[%0t] MEM[%04h] FAIL: expected=%04h actual=%04h",
                         $realtime, addr, expected, mem_out);
            end else
                $display("[%0t] MEM[%04h] PASS: %04h", $realtime, addr, mem_out);
        end
    endtask

    task reset_cpu;
        begin
            @(negedge clk);
            reset_n = 1'b0;
            test_normal = 1'b1;
            ext_we = 1'b0;
            repeat (4) @(negedge clk);
            // Keep reset asserted while loading external memory.
        end
    endtask

    // Observe public outputs only; works with RTL and timing netlists.
    // For these programs all expected OutR values differ from the reset
    // value and from the previous output, so transitions identify outputs.
    task run_cpu;
        input integer n_outputs;
        begin
            expected_count = n_outputs;
            out_count = 0;
            last_out = 16'h0000;
            cycles = 0;
            @(negedge clk);
            ext_we = 1'b0;
            reset_n = 1'b1;
            test_normal = 1'b0;
            while ((done !== 1'b1) && (cycles < MAX_CYCLES)) begin
                @(posedge clk); #(SETTLE);
                cycles = cycles + 1;
                if (OutR !== last_out) begin
                    if (out_count < expected_count)
                        check16("OutR", OutR, expected_out[out_count]);
                    else begin
                        tests = tests + 1;
                        errors = errors + 1;
                        $display("[%0t] Unexpected OutR: %04h", $realtime, OutR);
                    end
                    out_count = out_count + 1;
                    last_out = OutR;
                end
            end
            check16("HLT / done", {15'b0,done}, 16'h0001);
            check16("OutR count", out_count, expected_count);
            $display("Execution cycles: %0d", cycles);
            if (done !== 1'b1) begin
                $display("CPU TIMEOUT: MAX_CYCLES=%0d", MAX_CYCLES);
                // Stop CPU before any external memory checks.
                @(negedge clk); test_normal = 1'b1;
            end
        end
    endtask

    task finish_case;
        input [8*48-1:0] label;
        begin
            cases = cases + 1;
            if (errors == before_errors)
                $display("[%0t] %0s PASS", $realtime, label);
            else begin
                case_errors = case_errors + 1;
                $display("[%0t] %0s FAIL", $realtime, label);
            end
        end
    endtask

    initial begin
        $timeformat(-9, 0, " ns", 0);
        tests = 0; errors = 0; cases = 0; case_errors = 0;
        reset_n = 1'b0; test_normal = 1'b1; ext_we = 1'b0;
        ext_addr = 0; ext_data = 0;
        // Allow FPGA GSR to release before preload.
        repeat (10) @(negedge clk);
        reset_n = 1'b1; // Reassert reset in reset_cpu after GSR release.

        before_errors = errors;
        reset_cpu;
        // Program image (word addresses), translated from the handout.
        write_mem(16'h0000, 16'h1230); // LLI R2, #0x30
        write_mem(16'h0001, 16'h130F); // LLI R3, #0x0F
        write_mem(16'h0002, 16'h5C40); // MOV R4, R2
        write_mem(16'h0003, 16'h3C81); // ADDI R4, R4, #1
        write_mem(16'h0004, 16'h5980); // MOV R1, R4
        write_mem(16'h0005, 16'h1D20); // LDR R5, [R1, #0]
        write_mem(16'h0006, 16'h4121); // SUBI R1, R1, #1
        write_mem(16'h0007, 16'h3029); // CMP R1, R2
        write_mem(16'h0008, 16'hC305); // BCC +5
        write_mem(16'h0009, 16'h1820); // LDR R0, [R1, #0]
        write_mem(16'h000A, 16'h3015); // CMP R0, R5
        write_mem(16'h000B, 16'hC302); // BCC +2
        write_mem(16'h000C, 16'h2821); // STR R0, [R1, #1]
        write_mem(16'h000D, 16'hCEF8); // BAL -8
        write_mem(16'h000E, 16'h2D21); // STR R5, [R1, #1]
        write_mem(16'h000F, 16'h4361); // SUBI R3, R3, #1
        write_mem(16'h0010, 16'hC1F2); // BNE -14
        write_mem(16'h0011, 16'hE001); // HLT
        write_mem(16'h0030, 16'h0023);
        write_mem(16'h0031, 16'h0043);
        write_mem(16'h0032, 16'h0089);
        write_mem(16'h0033, 16'h0073);
        write_mem(16'h0034, 16'h0012);
        write_mem(16'h0035, 16'h0098);
        write_mem(16'h0036, 16'h0056);
        write_mem(16'h0037, 16'h0079);
        write_mem(16'h0038, 16'h0083);
        write_mem(16'h0039, 16'h0013);
        write_mem(16'h003A, 16'h0090);
        write_mem(16'h003B, 16'h0028);
        write_mem(16'h003C, 16'h0062);
        write_mem(16'h003D, 16'h0087);
        write_mem(16'h003E, 16'h0053);
        write_mem(16'h003F, 16'h0064);
        run_cpu(0);
        // Verify every element against independently sorted golden data.
        check_mem(16'h0030, 16'h0012);
        check_mem(16'h0031, 16'h0013);
        check_mem(16'h0032, 16'h0023);
        check_mem(16'h0033, 16'h0028);
        check_mem(16'h0034, 16'h0043);
        check_mem(16'h0035, 16'h0053);
        check_mem(16'h0036, 16'h0056);
        check_mem(16'h0037, 16'h0062);
        check_mem(16'h0038, 16'h0064);
        check_mem(16'h0039, 16'h0073);
        check_mem(16'h003A, 16'h0079);
        check_mem(16'h003B, 16'h0083);
        check_mem(16'h003C, 16'h0087);
        check_mem(16'h003D, 16'h0089);
        check_mem(16'h003E, 16'h0090);
        check_mem(16'h003F, 16'h0098);
        finish_case("INSERTION SORT");

        $display("----------------------------------------");
        $display("Total cases : %0d", cases);
        $display("Passed cases: %0d", cases-case_errors);
        $display("Failed cases: %0d", case_errors);
        $display("Total checks: %0d", tests);
        $display("Passed checks: %0d", tests-errors);
        $display("Failed checks: %0d", errors);
        if (errors == 0) $display("INSERTION_SORT TEST PASS");
        else             $display("INSERTION_SORT TEST FAIL");
        $display("----------------------------------------");
        $finish;
    end
endmodule
