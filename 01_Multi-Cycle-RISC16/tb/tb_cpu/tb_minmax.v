`timescale 1ns/1ps

module tb_minmax;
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
        // Handout typo at 06: MOV R0,R2 -> MOV R0,R1 (save old minimum candidate).
        // Handout code outputs MIN then MAX, despite the prose saying MAX then MIN.
        write_mem(16'h0000, 16'h1025); // LLI R0, #0x25
        write_mem(16'h0001, 16'h0800); // LHI R0, #0x00
        write_mem(16'h0002, 16'h1900); // LDR R1, [R0, #0]
        write_mem(16'h0003, 16'h1A01); // LDR R2, [R0, #1]
        write_mem(16'h0004, 16'h3029); // CMP R1, R2
        write_mem(16'h0005, 16'hC303); // BCC +3
        write_mem(16'h0006, 16'h5820); // MOV R0, R1
        write_mem(16'h0007, 16'h5940); // MOV R1, R2
        write_mem(16'h0008, 16'h5A00); // MOV R2, R0
        write_mem(16'h0009, 16'hE020); // OutR R1
        write_mem(16'h000A, 16'hE040); // OutR R2
        write_mem(16'h000B, 16'hE001); // HLT
        write_mem(16'h0025, 16'h0047);
        write_mem(16'h0026, 16'h0089);
        expected_out[0] = 16'h0047;
        expected_out[1] = 16'h0089;
        run_cpu(2);
        finish_case("MINMAX ASCENDING");

        before_errors = errors;
        reset_cpu;
        // Program remains in shared memory after reset.
        write_mem(16'h0025, 16'h0089);
        write_mem(16'h0026, 16'h0047);
        expected_out[0] = 16'h0047;
        expected_out[1] = 16'h0089;
        run_cpu(2);
        finish_case("MINMAX DESCENDING");

        $display("----------------------------------------");
        $display("Total cases : %0d", cases);
        $display("Passed cases: %0d", cases-case_errors);
        $display("Failed cases: %0d", case_errors);
        $display("Total checks: %0d", tests);
        $display("Passed checks: %0d", tests-errors);
        $display("Failed checks: %0d", errors);
        if (errors == 0) $display("MINMAX TEST PASS");
        else             $display("MINMAX TEST FAIL");
        $display("----------------------------------------");
        $finish;
    end
endmodule
